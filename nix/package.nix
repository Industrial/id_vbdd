# The vbdd binary (the demo suite) and the library's tests, built from
# Cargo.lock alone: no generated Cargo.nix, so a dependency bump (equilibrium's,
# or anyone's) needs no regeneration step. Apps use the crate, not this package:
# their own `vbdd` is `id_vbdd::live::main_with(suite, drivers)`.
{
  lib,
  rustPlatform,
}: let
  manifest = (lib.importTOML ../Cargo.toml).package;
in
  rustPlatform.buildRustPackage {
    pname = manifest.name;
    inherit (manifest) version;
    src = lib.fileset.toSource {
      root = ../.;
      fileset = lib.fileset.unions [../Cargo.toml ../Cargo.lock ../build.rs ../src ../spec ../fixtures];
    };
    cargoLock.lockFile = ../Cargo.lock;
    # The tests are the Voltaic `test` blocks: the runner against the demo app's
    # in-memory driver, and the live edge against a temporary directory.
    doCheck = true;
    meta = {
      inherit (manifest) description;
      homepage = manifest.repository;
      license = lib.licenses.mit;
      platforms = lib.platforms.unix;
      mainProgram = "vbdd";
    };
  }
