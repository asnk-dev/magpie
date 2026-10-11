{
  description = "Magpie CLI, desktop application, and NixOS web service";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  outputs =
    { self, nixpkgs }:
    let
      forAllSystems = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
      ];
    in
    {
      overlays.default = final: _prev: {
        magpie-cli = final.callPackage ./package.nix { };
        magpie-app = final.callPackage ./package.nix { gui = true; };
      };
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          magpie-cli = pkgs.callPackage ./package.nix { };
          magpie-app = pkgs.callPackage ./package.nix { gui = true; };
          default = self.packages.${system}.magpie-cli;
        }
      );
      apps = forAllSystems (system: {
        default = {
          type = "app";
          meta.description = "Magpie CLI";
          program = "${self.packages.${system}.magpie-cli}/bin/magpie-cli";
        };
        magpie-app = {
          meta.description = "Magpie desktop application";
          type = "app";
          program = "${self.packages.${system}.magpie-app}/bin/magpie-app";
        };
      });
      nixosModules.default = self.nixosModules.magpie;
      nixosModules.magpie = import ./module.nix;
      checks = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          inherit (self.packages.${system}) magpie-cli magpie-app;
          service = pkgs.callPackage ./service-test.nix { module = self.nixosModules.magpie; };
        }
      );
      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt);
    };
}
