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
    # 3. add CLI property selection with --props argument
    # 4. add test mode with --test flag for faster testing
    runkgcnn_cgcnnPatched = nixpkgs.runCommand "kgcnn_cgcnnPatched" {} ''
      mkdir -p $out
      patch -l -o $out/run.py ${jarvisLeaderboard}/jarvis_leaderboard/contributions/kgcnn_cgcnn/run.py < ${./kgcnn_cgcnn_run.patch}
    '';
  };

  mkDerivation = {
    src = ./.;
    installPhase =
      ''
      mkdir -p $out/bin
      cat > $out/bin/kgcnn_cgcnn <<EOF
      #!/bin/sh
      export JARVIS_BENCHMARKS_DIR=${jarvisLeaderboard}/jarvis_leaderboard/benchmarks
      export PATH=\$PATH:${config.deps.jarvisLb}/bin
      ${config.public.pyEnv}/bin/python ${config.deps.runkgcnn_cgcnnPatched}/run.py \$@
      EOF
      chmod +x $out/bin/kgcnn_cgcnn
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

    ml-dtypes.buildPythonPackage.dependencies= [config.public.config.groups.default.packages.numpy."1.24.3".public];

    tensorflow-io-gcs-filesystem.env.autoPatchelfIgnoreMissingDeps = ["libtensorflow_framework.so.2"];
    #tensorflow-io-gcs-filesystem.mkDerivation.propagatedBuildInputs = [config.public.pyEnv.pkgs.tensorflow];

    tensorflow-addons.buildPythonPackage.dependencies = [config.public.config.groups.default.packages.tensorflow."2.12.1".public];
  };
}
