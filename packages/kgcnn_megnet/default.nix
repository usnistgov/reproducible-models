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

  deps = {nixpkgs, ...}: {
    python = nixpkgs.python310;
    #tbb = nixpkgs.tbb;
    xorgDeps = with nixpkgs.xorg; [libXrender libXext libX11];
    # 1. use nix store path for benchmarks
    # 2. add store_dir param to data, get_request_data commands to avoid writing to site_packages
    # TODO: better matching of call to 'data', current one assumes space before function name
    runkgcnn_megnetPatched = nixpkgs.runCommand "runkgcnn_megnetPatched" {} ''
      mkdir -p $out
      cat ${jarvisLeaderboard}/jarvis_leaderboard/contributions/kgcnn_megnet/run.py \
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
    #numba.mkDerivation.propagatedBuildInputs = [config.deps.tbb]; # still fails
    numba.env.autoPatchelfIgnoreMissingDeps = ["libtbb.so.12"];

    rdkit.mkDerivation.propagatedBuildInputs = config.deps.xorgDeps;
    #rdkit.env.autoPatchelfIgnoreMissingDeps = ["libXrender.so.1" "libX11.so.6" "libXext.so.6"];

    #ml-dtypes.buildPythonPackage.dependencies = [config.public.pyEnv.pkgs.numpy]; # causes conflict?
    ml-dtypes.mkDerivation.buildInputs = [config.public.pyEnv.pkgs.numpy];

    tensorflow-io-gcs-filesystem.env.autoPatchelfIgnoreMissingDeps = ["libtensorflow_framework.so.2"];

    tensorflow-addons.env.autoPatchelfIgnoreMissingDeps = ["libtensorflow_framework.so.2"];
  };
}
