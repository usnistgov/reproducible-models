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


def run_to_local(model_name):
    """
    Copy run.py from jarvisLeaderboard to a local package and update imports and paths.
    
    This function:
    1. Creates a src directory in the package
    2. Copies run.py from jarvisLeaderboard
    3. Updates the run.py to use environment variables for data paths
    4. Updates default.nix to use the local copy
    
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
    
    # Copy run.py
    shutil.copy2(jl_run_path, pkg_run_path)
    
    # Make the file writable
    os.chmod(pkg_run_path, 0o644)
    
    # Update run.py
    print(f"Updating {pkg_run_path}...")
    
    with open(pkg_run_path, 'r') as f:
        content = f.read()
    
    # Update data imports to use store_dir
    content = re.sub(
        r'(data\([\'"][\w_]+[\'"]\))', 
        r'data(\1, store_dir=os.environ.get("JARVIS_STORE_DIR", os.path.expanduser("~/.cache/jarvis-tools")))', 
        content
    )
    
    # Update json_zip paths
    content = re.sub(
        r'[\'"]\.\.\/\.\.\/dataset\/(.+?)\.json\.zip[\'"]',
        r'os.environ.get("JARVIS_BENCHMARKS_DIR", "../../dataset") + \'/\1.json.zip\'',
        content
    )
    
    with open(pkg_run_path, 'w') as f:
        f.write(content)
    
    # Update default.nix
    default_nix_path = os.path.join(pkg_path, "default.nix")
    
    if os.path.exists(default_nix_path):
        print(f"Updating {default_nix_path}...")
        with open(default_nix_path, 'r') as f:
            default_nix = f.read()
        
        # Update runcfidPatched to use local file
        default_nix = re.sub(
            r'runCommand.*?\{.*?mkdir -p \$out.*?cat \${jarvisLeaderboard}.*?> \$out\/run\.py.*?\}\;',
            f'runCommand "{model_name}Patched" {{}} \'\'\n      mkdir -p $out\n      cp ${{./src/run.py}} $out/run.py\n    \'\';',
            default_nix,
            flags=re.DOTALL
        )
        
        # Add JARVIS_BENCHMARKS_DIR environment variable
        default_nix = re.sub(
            r'export JARVIS_STORE_DIR=\$\{config\.deps\.jarvis-db-cache\}',
            'export JARVIS_STORE_DIR=${config.deps.jarvis-db-cache}\n      export JARVIS_BENCHMARKS_DIR=${jarvisLeaderboard}/jarvis_leaderboard/benchmarks',
            default_nix
        )
        
        with open(default_nix_path, 'w') as f:
            f.write(default_nix)
    
    print("Done! You should now:")
    print(f"1. Verify modifications in {pkg_run_path}")
    print(f"2. Verify changes to {default_nix_path}")
    print("3. Commit changes with: git add packages/{model_name}/src/ packages/{model_name}/default.nix")
    print(f"4. git commit -m \"Add local copy of {model_name} run.py for easier modification\"")
    
    return True


def main():
    """Command line interface for run_to_local."""
    parser = argparse.ArgumentParser(
        description="Copy run.py from jarvisLeaderboard to local package and update it"
    )
    parser.add_argument(
        "model", help="Name of the model package (e.g., cfid, kgcnn_megnet)"
    )
    args = parser.parse_args()
    
    success = run_to_local(args.model)
    sys.exit(0 if success else 1)


if __name__ == "__main__":
    main()