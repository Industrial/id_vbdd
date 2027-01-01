{
  description = "id_vbdd: behaviour-driven tests as typed Voltaic values, with a parallel runner, change files and model coverage";

  # Consumers set `inputs.nixpkgs.follows`, so this pin only matters for
  # building the repository on its own. The flake takes nothing from devenv:
  # devenv.nix is the development environment, this file is what consumers get.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  # The coverage gate's tool, for devenv.nix's `coverage` script, which reads
  # this input's pin from flake.lock. It is here, tag-pinned, so equilibrium
  # moves it like any other id_v* pin; the outputs below never use it.
  inputs.id_vcov = {
    url = "github:Industrial/id_vcov/v0.2.2";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  # The `voltaic` binary (fmt), at the version of Cargo.toml's voltaic-driver pin, for
  # devenv.nix's `lint` and the pre-commit hook. Moved by hand with that pin, never alone;
  # the outputs below never use it.
  inputs.voltaic = {
    url = "github:Industrial/voltaic/v3.1.0";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = {
    self,
    nixpkgs,
    ...
  }: let
    systems = ["x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin"];
    forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
  in {
    packages = forAllSystems (pkgs: rec {
      id_vbdd = pkgs.callPackage ./nix/package.nix {};
      default = id_vbdd;
    });

    overlays.default = final: _prev: {
      id_vbdd = final.callPackage ./nix/package.nix {};
    };

    checks = forAllSystems (pkgs: {
      # The package builds with its tests on (nix/package.nix: doCheck).
      package = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
    });

    formatter = forAllSystems (pkgs: pkgs.alejandra);
  };
}
