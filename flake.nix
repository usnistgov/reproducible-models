{
  description = "Experiments in reproducible ML environments and workflows";

  # We import the latest commit of dream2nix main branch and instruct nix to
  # re-use the nixpkgs revision referenced by dream2nix.
  # This is what dream2nix tests in CI with, though we could use
  # some other recent nixpkgs commit here.
  inputs = {
    dream2nix.url = "github:nix-community/dream2nix";
    nixpkgs.follows = "dream2nix/nixpkgs";
    jarvisLeaderboard = {
      url = "github:usnistgov/jarvis_leaderboard";
      flake = false;
    };
  };

  outputs = {
    self,
    dream2nix,
    nixpkgs,
    jarvisLeaderboard,
  }: let
    # A helper that helps us define the attributes below for
    # all systems we care about.
    eachSystem = nixpkgs.lib.genAttrs [
      "aarch64-darwin"
      "aarch64-linux"
      "x86_64-darwin"
      "x86_64-linux"
    ];
  in {
    packages = eachSystem (system:
      dream2nix.lib.importPackages {
        # All packages defined in ./packages/<name> are automatically added to the flake outputs
        # e.g., 'packages/hello/default.nix' becomes '.#hello'
        projectRoot = ./.;
        projectRootFile = "flake.nix";
        packagesDir = ./packages;
        packageSets.nixpkgs = nixpkgs.legacyPackages.${system};
        packageSets.self.packages = self.packages.${system};
        specialArgs.jarvisLeaderboard = jarvisLeaderboard;
      });
    apps = eachSystem (
      system: {
        module-list = {
          type = "app";
          program = "${self.packages.${system}.tools}/bin/module-list";
        };
        run-to-local = {
          type = "app";
          program = "${self.packages.${system}.tools}/bin/run-to-local";
        };
        create-patch = {
          type = "app";
          program = "${self.packages.${system}.tools}/bin/create-patch";
        };
      }
    );
    jarvisLeaderboard = jarvisLeaderboard.outPath;
  };
}
