{
  description = "AirMedia Share: present a Linux desktop or window on a Crestron AirMedia TV";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: {
        airmedia-share = pkgs.callPackage ./package.nix { };
        default = self.packages.${pkgs.stdenv.hostPlatform.system}.airmedia-share;
      });

      overlays.default = final: _prev: {
        airmedia-share = final.callPackage ./package.nix { };
      };
    };
}
