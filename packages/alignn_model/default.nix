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
    runalignn_modelPatched = nixpkgs.runCommand "runalignn_modelPatched" {} ''
        mkdir -p $out
        patch -o $out/run.py ${jarvisLeaderboard}/jarvis_leaderboard/contributions/alignn_model/run.py ${./runpy.patch}
      '';
  };

  mkDerivation = {
    src = ./.;
    # following is mainly needed because of the ipython magic commands
    # though I'm also currently using it to tell the (patched) script where the benchmarks data is
    # and distinguish between the full run and a test run with only 3 training steps
    installPhase =
      ''
      mkdir -p $out/bin
      cat > $out/bin/alignn_model <<EOF
      #!/bin/sh
      ${config.public.pyEnv}/bin/ipython ${config.deps.runalignn_modelPatched}/run.py ${jarvisLeaderboard}/jarvis_leaderboard/benchmarks "\$@"
      EOF
      chmod +x $out/bin/alignn_modelElemNet1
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
    sklearn.env.SKLEARN_ALLOW_DEPRECATED_SKLEARN_PACKAGE_INSTALL = "True";
    tensorflow-io-gcs-filesystem.env.autoPatchelfIgnoreMissingDeps = ["libtensorflow_framework.so.2"];
  };
}
