#!/usr/bin/env python3
"""
Tools for copying run.py files from jarvisLeaderboard to local packages and updating them.
"""

import os
import sys
import shutil
import re
import argparse
import subprocess
from pathlib import Path


def run_to_local(model_name, patch_dirs=False):
    """
    Copy run.py from jarvisLeaderboard to a local package and optionally patch it.
    
    This function performs two distinct operations:
    1. Copy operation (always done):
       - Creates a src directory in the package
       - Copies run.py from jarvisLeaderboard without changes
       - Updates default.nix to use the local copy
       
    2. Patch operation (only when patch_dirs=True):
       - Updates the run.py to use environment variables for data paths
       - Modifies default.nix to set environment variables
    
    Args:
        model_name: Name of the model package (e.g., "cfid", "kgcnn_megnet")
        patch_dirs: If True, also patch the directories and data calls in run.py
    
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
    
    # Check if jarvisLeaderboard is built
    result_path = os.path.join(repo_root, "result")
    if not os.path.exists(result_path):
        print("Building jarvisLeaderboard...")
        try:
            subprocess.run(["nix", "build", ".#jarvisLeaderboard"], check=True)
        except subprocess.CalledProcessError:
            print("Error: Failed to build jarvisLeaderboard", file=sys.stderr)
            return False
    
    # Define paths
    jl_path = os.path.join(result_path, "jarvis_leaderboard/contributions", model_name)
    jl_run_path = os.path.join(jl_path, "run.py")
    
    pkg_path = os.path.join(repo_root, "packages", model_name)
    pkg_src_path = os.path.join(pkg_path, "src")
    pkg_run_path = os.path.join(pkg_src_path, "run.py")
    
    # Check if model directory exists
    if not os.path.exists(pkg_path):
        print(f"Error: Package directory '{pkg_path}' does not exist", file=sys.stderr)
        return False
    
    # Check if jarvisLeaderboard has the model
    if not os.path.exists(jl_run_path):
        print(f"Error: run.py not found in jarvisLeaderboard for {model_name}", file=sys.stderr)
        return False
    
    # Create src directory
    os.makedirs(pkg_src_path, exist_ok=True)
    
    # Only copy and change permissions if the file doesn't exist yet
    # This avoids overwriting local changes when running with --patch_dirs
    if not os.path.exists(pkg_run_path):
        print(f"Copying {jl_run_path} to {pkg_run_path}...")
        shutil.copy2(jl_run_path, pkg_run_path)
        
        # Make the file writable
        os.chmod(pkg_run_path, 0o644)
    else:
        print(f"File {pkg_run_path} already exists, skipping copy...")
    
    # Update default.nix only if file doesn't exist or we're not in patch mode
    default_nix_path = os.path.join(pkg_path, "default.nix")
    
    if os.path.exists(default_nix_path) and (not os.path.exists(pkg_run_path) or not patch_dirs):
        print(f"Updating {default_nix_path} to use local run.py...")
        with open(default_nix_path, 'r') as f:
            default_nix = f.read()
        
        # Only update the path to run.py if it hasn't been done already
        if "./src/run.py" not in default_nix:
            # Update run script to use local file
            default_nix = re.sub(
                r'runCommand.*?\{.*?mkdir -p \$out.*?cat \${jarvisLeaderboard}.*?> \$out\/run\.py.*?\'\'\;',
                f'runCommand "{model_name}Patched" {{}} \'\'\n      mkdir -p $out\n      cp ${{./src/run.py}} $out/run.py\n    \'\';',
                default_nix,
                flags=re.DOTALL
            )
            
            with open(default_nix_path, 'w') as f:
                f.write(default_nix)
        else:
            print(f"Default.nix already uses ./src/run.py, skipping this update...")
    
    # Only patch files if requested
    if patch_dirs:
        print(f"Patching {pkg_run_path} to use environment variables...")
        
        with open(pkg_run_path, 'r') as f:
            content = f.read()
        
        # Update data imports to use store_dir
        # First handle variable parameters like data(name)
        content = re.sub(
            r'data\(([a-zA-Z_][a-zA-Z0-9_]*)\)', 
            r'data(\1, store_dir=os.environ.get("JARVIS_STORE_DIR", os.path.expanduser("~/.cache/jarvis-tools")))', 
            content
        )
        
        # Then handle string literals like data("dft_3d")
        content = re.sub(
            r'data\([\'"]([^\'"]*)[\'"]\)', 
            r'data("\1", store_dir=os.environ.get("JARVIS_STORE_DIR", os.path.expanduser("~/.cache/jarvis-tools")))', 
            content
        )
        
        # Update json_zip paths
        # Use a raw string to avoid escape issues
        content = re.sub(
            r'[\'"]\.\.\/\.\.\/dataset\/(.+?)\.json\.zip[\'"]',
            'os.environ.get("JARVIS_BENCHMARKS_DIR", "../../dataset") + \'/\\1.json.zip\'',
            content
        )
        
        # Remove any escaped quotes that might have been introduced
        content = content.replace("\\'", "'")
        
        with open(pkg_run_path, 'w') as f:
            f.write(content)
        
        # Update default.nix to add environment variables
        if os.path.exists(default_nix_path):
            print(f"Updating {default_nix_path} to add environment variables...")
            with open(default_nix_path, 'r') as f:
                default_nix = f.read()
            
            # Add JARVIS_BENCHMARKS_DIR environment variable if it doesn't exist
            if "JARVIS_BENCHMARKS_DIR" not in default_nix:
                default_nix = re.sub(
                    r'export JARVIS_STORE_DIR=\$\{config\.deps\.jarvis-db-cache\}',
                    'export JARVIS_STORE_DIR=${config.deps.jarvis-db-cache}\n      export JARVIS_BENCHMARKS_DIR=${jarvisLeaderboard}/jarvis_leaderboard/benchmarks',
                    default_nix
                )
                
                with open(default_nix_path, 'w') as f:
                    f.write(default_nix)
    
    print("Done! You should now:")
    
    if not patch_dirs:
        print(f"1. Verify the local copy of run.py in {pkg_run_path}")
        print(f"2. Verify changes to {default_nix_path}")
        print(f"3. Commit the initial copy: git add packages/{model_name}/src/ packages/{model_name}/default.nix")
        print(f"4. git commit -m \"Add local copy of {model_name} run.py for easier modification\"")
        print(f"5. Then optionally patch paths: nix run .#run-to-local -- --patch_dirs {model_name}")
    else:
        print(f"1. Verify the patched run.py in {pkg_run_path}")
        print(f"2. Verify environment variable changes in {default_nix_path}")
        print(f"3. Commit the patches: git add packages/{model_name}/src/run.py packages/{model_name}/default.nix")
        print(f"4. git commit -m \"Patch {model_name} run.py to use environment variables for paths\"")
    
    return True


def main():
    """Command line interface for run_to_local."""
    parser = argparse.ArgumentParser(
        description="Copy run.py from jarvisLeaderboard to local package and optionally patch paths"
    )
    parser.add_argument(
        "model", help="Name of the model package (e.g., cfid, kgcnn_megnet)"
    )
    parser.add_argument(
        "--patch_dirs", 
        action="store_true",
        help="Patch the run.py file to use environment variables for data paths"
    )
    args = parser.parse_args()
    
    success = run_to_local(args.model, patch_dirs=args.patch_dirs)
    sys.exit(0 if success else 1)


if __name__ == "__main__":
    main()