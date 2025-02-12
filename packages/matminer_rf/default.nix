{
  config,
  lib,
  dream2nix,
  jarvisLeaderboard,
  ...
}: {
  imports = [
    dream2nix.modules.dream2nix.WIP-python-pdm
  ];

  deps = {nixpkgs, self, ...}: {
    python = nixpkgs.python310;
    # 1. use nix store path for benchmarks
    # 2. add store_dir param to data, get_request_data commands to avoid writing to site_packages
    jarvis-db-cache = self.packages.jarvis-db-cache;
    runmatminer_rfPatched = nixpkgs.runCommand "runmatminer_rfPatched" {} ''
      mkdir -p $out
      cat ${jarvisLeaderboard}/jarvis_leaderboard/contributions/matminer_rf/run.py \
       | sed -E 's|../../benchmarks|${jarvisLeaderboard}/jarvis_leaderboard/benchmarks|g' \
       | sed -E 's|get_request_data\((.*)\)$|get_request_data(\1, store_dir=os.environ.get("JARVIS_STORE_DIR", os.path.expanduser("~/.cache/jarvis-tools")))|g' \
       | sed -E 's| data\((.*)\)$| data(\1, store_dir=os.environ.get("JARVIS_STORE_DIR", os.path.expanduser("~/.cache/jarvis-tools")))|g' \
       > $out/run.py
    '';
  };

  mkDerivation = {
    src = ./.;
    installPhase =
      ''
      mkdir -p $out/bin
      cat > $out/bin/matminer_rf <<EOF
      #!/bin/sh
      export JARVIS_STORE_DIR=${config.deps.jarvis-db-cache}
      ${config.public.pyEnv}/bin/python ${config.deps.runmatminer_rfPatched}/run.py
      EOF
      chmod +x $out/bin/matminer_rf
    '';
  };

  pdm.lockfile = ./pdm.lock;
  pdm.pyproject = ./pyproject.toml;

  buildPythonPackage = {
    pythonImportsCheck = [
      "jarvis"
    ];
  };
}
