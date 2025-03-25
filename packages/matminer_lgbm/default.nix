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
    # TODO: better matching of call to 'data', current one assumes space before function name
    jarvis-db-cache = self.packages.jarvis-db-cache;
    runmatminer_lgbmPatched = nixpkgs.runCommand "matminer_lgbmPatched" {} ''
      mkdir -p $out
      patch -o $out/run.py ${jarvisLeaderboard}/jarvis_leaderboard/contributions/matminer_lgbm/run.py < ${./matminer_lgbm_run.patch}
    '';
  };

  mkDerivation = {
    src = ./.;
    installPhase =
      ''
      mkdir -p $out/bin
      cat > $out/bin/matminer_lgbm <<EOF
      #!/bin/sh
      export JARVIS_STORE_DIR=${config.deps.jarvis-db-cache}
      export JARVIS_BENCHMARKS_DIR=${jarvisLeaderboard}/jarvis_leaderboard/benchmarks
      ${config.public.pyEnv}/bin/python ${config.deps.runmatminer_lgbmPatched}/run.py \$@
      EOF
      chmod +x $out/bin/matminer_lgbm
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
