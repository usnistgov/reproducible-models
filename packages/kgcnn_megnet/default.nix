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
    #tbb = nixpkgs.tbb;
    xorgDeps = with nixpkgs.xorg; [libXrender libXext libX11];
    jarvisLb = self.packages.jarvisLb;
    # 1. use nix store path for benchmarks
    # 2. add store_dir param to data, get_request_data commands to avoid writing to site_packages
    # TODO: better matching of call to 'data', current one assumes space before function name
    runkgcnn_megnetPatched = nixpkgs.runCommand "runkgcnn_megnetPatched" {} ''
      mkdir -p $out
      cat ${jarvisLeaderboard}/jarvis_leaderboard/contributions/kgcnn_megnet/run.py \
       | sed -E 's|jarvis_populate_data\.py|${config.deps.jarvisLb}/bin/jarvis_populate_data.py|' \
       | sed -E 's|^# tasks |tasks |' \
       | sed -E 's|../../benchmarks|${jarvisLeaderboard}/jarvis_leaderboard/benchmarks|g' \
       | sed -E 's|get_request_data\((.*)\)$|get_request_data(\1, store_dir=os.path.join(os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache")), "jarvis-tools"))|g' \
       | sed -E 's| data\((.*)\)$| data(\1, store_dir=os.path.join(os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache")), "jarvis-tools"))|g' \
       > $out/run.py
    '';
  };

  mkDerivation = {
    src = ./.;
    installPhase =
      ''
      mkdir -p $out/bin
      cat > $out/bin/kgcnn_megnet <<EOF
      #!/bin/sh
      ${config.public.pyEnv}/bin/python ${config.deps.runkgcnn_megnetPatched}/run.py
      EOF
      chmod +x $out/bin/kgcnn_megnet
    '';
  };

  pdm.lockfile = ./pdm.lock;
  pdm.pyproject = ./pyproject.toml;

  buildPythonPackage = {
    pythonImportsCheck = [
      "jarvis"
    ];
  };

  overrides = {
    #numba.mkDerivation.propagatedBuildInputs = [config.deps.tbb]; # still fails?
    numba.env.autoPatchelfIgnoreMissingDeps = ["libtbb.so.12"];

    rdkit.mkDerivation.propagatedBuildInputs = config.deps.xorgDeps;

    ml-dtypes.buildPythonPackage.dependencies= [config.public.config.groups.default.packages.numpy."1.26.4".public];

    tensorflow-io-gcs-filesystem.env.autoPatchelfIgnoreMissingDeps = ["libtensorflow_framework.so.2"];
    #tensorflow-io-gcs-filesystem.mkDerivation.propagatedBuildInputs = [config.public.pyEnv.pkgs.tensorflow];

    tensorflow-addons.buildPythonPackage.dependencies = [config.public.config.groups.default.packages.tensorflow."2.18.0".public];
  };
}
