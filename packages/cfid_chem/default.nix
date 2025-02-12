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
    runcfid_chemPatched = nixpkgs.runCommand "runcfid_chemPatched" {} ''
      mkdir -p $out
      cat ${jarvisLeaderboard}/jarvis_leaderboard/contributions/cfid_chem/run.py \
       | sed -E 's|^#props(.*)|props\1|g' \
       | sed -E 's|../../dataset|${jarvisLeaderboard}/jarvis_leaderboard/benchmarks|g' \
       | sed -E 's|get_request_data\((.*)\)$|get_request_data(\1, store_dir=os.environ.get("JARVIS_STORE_DIR", os.path.expanduser("~/.cache/jarvis-tools")))|g' \
       | sed -E 's| data\((.*)\)$| data(\1, store_dir=os.environ.get("JARVIS_STORE_DIR", os.path.expanduser("~/.cache/jarvis-tools")))|g' \
       | sed -E 's|\(data\((.*)\)\)|(data(\1, store_dir=os.environ.get("JARVIS_STORE_DIR", os.path.expanduser("~/.cache/jarvis-tools"))))|g' \
       > $out/run.py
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
      ${config.public.pyEnv}/bin/python ${config.deps.runcfid_chemPatched}/run.py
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
