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
    # TODO: better matching of call to 'data', this appears a bit dangerous
    jarvis-db-cache = self.packages.jarvis-db-cache;
    # NOTE: ^#props line is to make it run only exfoliation energy benchmark
    runcfid_chemPatched = nixpkgs.runCommand "cfid_chemPatched" {} ''
      mkdir -p $out
      patch -o $out/run.py ${jarvisLeaderboard}/jarvis_leaderboard/contributions/cfid_chem/run.py < ${./cfid_chem_run.patch}
    '';
  };

  mkDerivation = {
    src = ./.;
    installPhase =
      ''
      mkdir -p $out/bin
      cat > $out/bin/cfid_chem <<EOF
      #!/bin/sh
      export JARVIS_STORE_DIR=${config.deps.jarvis-db-cache}
      export JARVIS_BENCHMARKS_DIR=${jarvisLeaderboard}/jarvis_leaderboard/benchmarks
      ${config.public.pyEnv}/bin/python ${config.deps.runcfid_chemPatched}/run.py \$@
      EOF
      chmod +x $out/bin/cfid_chem
    '';
  };

  # TODO: Do these need to be changed based on the system?
  # FIXME: lightgbm on osx will look for openmp in wrong places
  pdm.lockfile = ./pdm.lock;
  pdm.pyproject = ./pyproject.toml;

  buildPythonPackage = {
    pythonImportsCheck = [
      "jarvis"
    ];
  };
}
