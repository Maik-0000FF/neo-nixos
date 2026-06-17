{
  description = "neo - NixOS Equalize Operations: keep your repos in sync with a central git remote";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (system: pkgs: rec {
        neo = pkgs.writeShellApplication {
          name = "neo";
          runtimeInputs = [ pkgs.git pkgs.openssh pkgs.coreutils ];
          bashOptions = [ "nounset" "pipefail" ];   # no errexit: a failing repo must not abort the run
          text = builtins.readFile ./neo;
        };
        default = neo;
      });

      apps = forAllSystems (system: pkgs: {
        default = {
          type = "app";
          program = "${self.packages.${system}.neo}/bin/neo";
        };
      });
    };
}
