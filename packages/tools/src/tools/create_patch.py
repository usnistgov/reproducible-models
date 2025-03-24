#!/usr/bin/env python3
"""
Tool for creating patch files from local run.py modifications.

This script:
1. Finds the first git commit that added src/run.py
2. Creates a patch file from changes since that commit
3. Updates default.nix to patch the jarvisLeaderboard file
4. Suggests steps to remove the now redundant src/run.py
"""

import os
import sys
import re
import argparse
import subprocess
from pathlib import Path


def create_patch(model_name):
    """
    Create a patch file for a model's run.py and update default.nix.
    
    Args:
        model_name: Name of the model package (e.g., "cfid", "kgcnn_megnet")
    
    Returns:
        bool: True if successful, False otherwise
    """
    # Get repo root
    try:
        repo_root = subprocess.check_output(
            ["git", "rev-parse", "--show-toplevel"], 
            text=True
        ).strip()
    except subprocess.CalledProcessError:
        print("Error: Not in a git repository", file=sys.stderr)
        return False
    
    # Define paths
    pkg_path = os.path.join(repo_root, "packages", model_name)
    pkg_src_path = os.path.join(pkg_path, "src")
    pkg_run_path = os.path.join(pkg_src_path, "run.py")
    default_nix_path = os.path.join(pkg_path, "default.nix")
    patch_file_path = os.path.join(pkg_path, f"{model_name}_run.patch")
    
    # Check if model directory exists
    if not os.path.exists(pkg_path):
        print(f"Error: Package directory '{pkg_path}' does not exist", file=sys.stderr)
        return False
    
    # Check if run.py exists
    if not os.path.exists(pkg_run_path):
        print(f"Error: run.py not found at {pkg_run_path}", file=sys.stderr)
        return False
    
    # Find the first commit that added the file
    try:
        first_commit = subprocess.check_output(
            ["git", "log", "--diff-filter=A", "--format=%H", "-1", "--", pkg_run_path],
            text=True
        ).strip()
        
        if not first_commit:
            print(f"Error: Could not find the commit that added {pkg_run_path}", file=sys.stderr)
            return False
        
        print(f"Found first commit: {first_commit}")
    except subprocess.CalledProcessError as e:
        print(f"Error finding first commit: {e}", file=sys.stderr)
        return False
    
    # Create patch file
    print(f"Creating patch file from changes since {first_commit}...")
    try:
        # Use direct git diff to file instead of subprocess.check_output
        with open(patch_file_path, 'w') as patch_file:
            result = subprocess.run(
                ["git", "diff", f"{first_commit}..HEAD", "--", pkg_run_path],
                stdout=patch_file,
                stderr=subprocess.PIPE,
                text=True,
                check=True
            )
        
        # Check if patch file is empty
        if os.path.getsize(patch_file_path) == 0:
            print(f"Error: No changes found since first commit for {pkg_run_path}", file=sys.stderr)
            os.unlink(patch_file_path)  # Remove empty file
            return False
            
        print(f"Patch file created: {patch_file_path}")
    except subprocess.CalledProcessError as e:
        print(f"Error creating patch file: {e}", file=sys.stderr)
        if os.path.exists(patch_file_path):
            os.unlink(patch_file_path)  # Clean up on error
        return False
    
    # Update default.nix
    if os.path.exists(default_nix_path):
        print(f"Updating {default_nix_path} to use patch file...")
        with open(default_nix_path, 'r') as f:
            default_nix = f.read()
        
        # Look for the typical pattern in default.nix
        if "./src/run.py" in default_nix:
            # Update the runCommand to patch the original file
            default_nix = re.sub(
                r'runCommand.*?\{.*?mkdir -p \$out.*?cp \${\.\/src\/run\.py} \$out\/run\.py.*?\'\'\;',
                f'runCommand "{model_name}Patched" {{}} \'\'\n      mkdir -p $out\n      patch -o $out/run.py ${{jarvisLeaderboard}}/jarvis_leaderboard/contributions/{model_name}/run.py < ${{./{model_name}_run.patch}}\n    \'\';',
                default_nix,
                flags=re.DOTALL
            )
            
            with open(default_nix_path, 'w') as f:
                f.write(default_nix)
        else:
            print(f"Warning: Could not find ./src/run.py pattern in {default_nix_path}")
            print("You may need to manually update default.nix to use the patch file.")
            return False
    
    # Stage the changes
    try:
        subprocess.run(["git", "add", patch_file_path, default_nix_path], check=True)
        print(f"Staged {patch_file_path} and {default_nix_path} for commit")
    except subprocess.CalledProcessError as e:
        print(f"Warning: Could not stage changes: {e}", file=sys.stderr)
    
    print("\nNext steps:")
    print(f"1. Test if the patched version works: nix run .#{model_name}")
    print(f"2. Remove the now redundant src directory: rm -rf {pkg_src_path}")
    print(f"3. Commit all changes: git add -A packages/{model_name}/")
    print(f"4. git commit -m \"Refactor {model_name} to use patch file instead of modifying run.py\"")
    
    return True


def main():
    """Command line interface for create_patch."""
    parser = argparse.ArgumentParser(
        description="Create a patch file from local run.py modifications and update default.nix"
    )
    parser.add_argument(
        "model", help="Name of the model package (e.g., cfid, kgcnn_megnet)"
    )
    args = parser.parse_args()
    
    success = create_patch(args.model)
    sys.exit(0 if success else 1)


if __name__ == "__main__":
    main()