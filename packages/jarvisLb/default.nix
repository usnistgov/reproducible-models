# package with dependencies defined via pyproject.toml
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
    # TODO: better matching of call to 'data', this appears a bit dangerous
    jarvis-db-cache = self.packages.jarvis-db-cache;
    populate_data_patched = nixpkgs.runCommand "jarvis_populate_data_patched" {} ''
      mkdir -p $out
      cat ${jarvisLeaderboard}/jarvis_leaderboard/jarvis_populate_data.py \
       | sed -E 's|import jarvis_leaderboard||g' \
       | sed -E 's|jarvis_leaderboard\.__path__\[0\]|"${jarvisLeaderboard}/jarvis_leaderboard"|g' \
       | sed -E 's| data\((.*)\)$| data(\1, store_dir="${config.deps.jarvis-db-cache}")|g' \
       > $out/jarvis_populate_data.py
    '';
  };

  mkDerivation = {
    src = ./.;
    installPhase =
      ''
      mkdir -p $out/bin
      cat ${config.deps.populate_data_patched}/jarvis_populate_data.py > $out/bin/jarvis_populate_data.py
      chmod +x $out/bin/jarvis_populate_data.py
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
