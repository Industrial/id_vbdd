# The development environment, for people and agents alike.
#
#   devenv shell              a shell with the toolchain; installs the git hooks, runs none
#   devenv shell -- CMD       one command with the toolchain, no interactive shell
#   devenv shell -- coverage  line coverage of the .vlt source, gated by coverage.toml
#   devenv shell -- lint      voltaic fmt --check on src, vbdd lint --docs (also the end of `check`)
#   devenv shell -- tools-e2e convert, lint and mutants on fixtures/crate
#   devenv test               the gate CI runs: `check`, then `check-nix`
#
# The gate is split so a quick loop needs no Nix build: `check` is cargo only,
# `check-nix` builds the flake's checks (the package with its tests).
{
  pkgs,
  lib,
  ...
}: let
  # id_vcov at the pin of flake.nix's `id_vcov` input (equilibrium moves it
  # there), built by its overlay on this environment's nixpkgs.
  vcovLock = (builtins.fromJSON (builtins.readFile ./flake.lock)).nodes.id_vcov.locked;
  vcov = builtins.getFlake "github:${vcovLock.owner}/${vcovLock.repo}/${vcovLock.rev}?narHash=${vcovLock.narHash}";
  inherit (vcov.overlays.default pkgs pkgs) id_vcov;
  # The voltaic binary (fmt) at flake.nix's `voltaic` input: 3.1.0, Cargo.toml's
  # voltaic-driver pin.
  voltaicLock = (builtins.fromJSON (builtins.readFile ./flake.lock)).nodes.voltaic.locked;
  voltaicFlake = builtins.getFlake "github:${voltaicLock.owner}/${voltaicLock.repo}/${voltaicLock.rev}?narHash=${voltaicLock.narHash}";
  inherit (voltaicFlake.packages.${pkgs.stdenv.hostPlatform.system}) voltaic;
  # A hook that runs cargo: the hook environment has no toolchain of its own, so it gets the
  # same nixpkgs cargo, rustc and C compiler as the shell.
  cargoHook = name: command:
    pkgs.writeShellScript name ''
      export PATH=${lib.makeBinPath [pkgs.cargo pkgs.rustc pkgs.stdenv.cc pkgs.git]}:$PATH
      exec ''${VBDD_HOOK_WRAP:-systemd-run --user --scope -q -p MemoryMax=8G --} ${command}
    '';
in {
  languages.rust.enable = true;

  packages = [
    pkgs.alejandra
    pkgs.gitleaks
    pkgs.gh
    # Line coverage (`coverage`): nixpkgs' rustc has the profiler runtime, and
    # llvm-cov/llvm-profdata must come from its own LLVM.
    pkgs.cargo-llvm-cov
    id_vcov
    voltaic
  ];

  env.LLVM_COV = "${pkgs.rustc.llvm}/bin/llvm-cov";
  env.LLVM_PROFDATA = "${pkgs.rustc.llvm}/bin/llvm-profdata";

  scripts = {
    check.exec = ''
      set -euo pipefail
      cargo fmt --check
      cargo clippy --locked --all-targets -- -D warnings
      cargo test --locked
      # The unit layer alone: it builds, passes and has no id_effect in its tree.
      cargo clippy --locked --all-targets --no-default-features --features unit -- -D warnings
      cargo test --locked --no-default-features --features unit
      if cargo tree --locked -e normal --no-default-features --features unit | grep -q id_effect; then
        echo "the unit layer depends on id_effect" >&2
        exit 1
      fi
      cargo build --locked --no-default-features
      cargo package --locked --allow-dirty --quiet
      lint
    '';
    # id_vbdd's own lint on itself: no `test` block, no stray Rust test, no raw scenario, every
    # scenario acts and checks, every spec wired, every public item documented.
    lint.exec = ''
      set -euo pipefail
      # src formatted; specs are not (voltaic fmt 3.1.0 puts a whole suite on one line).
      git ls-files -z 'src/*.vlt' | xargs -0 -r voltaic fmt --check
      cargo run --locked --quiet --bin vbdd -- lint --docs .
    '';
    # Voltaic's generated Rust lives in OUT_DIR, under target/, which
    # cargo-llvm-cov's default ignore pattern hides; the report keeps it and
    # drops only the toolchain and dependencies. id_vcov then maps the
    # generated lines onto the .vlt lines and gates on coverage.toml's `min`;
    # the table is also kept in target/cov.txt, for CI's job summary.
    coverage.exec = ''
      set -euo pipefail
      cargo llvm-cov --locked --no-report
      cargo llvm-cov report --no-default-ignore-filename-regex \
        --ignore-filename-regex '/rustc/|/\.cargo/(registry|git)/|/nix/store/' \
        --lcov --output-path target/cov.lcov
      id_vcov check --lcov target/cov.lcov | tee target/cov.txt
    '';
    # The tools on a real crate (fixtures/e2e.sh): convert, lint and mutants, Ctrl-C included.
    tools-e2e.exec = ''
      set -euo pipefail
      cargo build --locked --bin vbdd
      VBDD="$(realpath "''${CARGO_TARGET_DIR:-target}")/debug/vbdd" bash fixtures/e2e.sh
    '';
    check-nix.exec = ''
      set -euo pipefail
      git ls-files -z "*.nix" | xargs -0 alejandra --check --quiet
      nix flake check -L
    '';
  };

  # Hooks run at commit time only; entering the shell installs them and runs nothing.
  git-hooks.hooks = {
    rustfmt.enable = true;
    alejandra.enable = true;
    gitleaks = {
      enable = true;
      name = "gitleaks";
      # gitleaks shells out to git, which the hook environment does not have.
      entry = "${pkgs.writeShellScript "gitleaks-staged" ''
        export PATH=${pkgs.git}/bin:$PATH
        exec ${pkgs.gitleaks}/bin/gitleaks git --pre-commit --staged --redact --no-banner
      ''}";
      pass_filenames = false;
    };
    # The staged .vlt of src, as `voltaic fmt` leaves them (specs are exempt, see `lint`).
    vlt-fmt = {
      enable = true;
      name = "voltaic fmt";
      entry = "${voltaic}/bin/voltaic fmt --check";
      files = "^src/.*\\.vlt$";
    };
    # The BDD rules on every commit that touches code: the lint, then the scenarios (lib tests).
    # Cargo runs inside `$VBDD_HOOK_WRAP` (default: a user scope capped at 8 GB), so a hook's
    # build cannot take the machine down.
    vbdd-lint = {
      enable = true;
      name = "vbdd lint --docs";
      entry = "${cargoHook "vbdd-lint" "cargo run --locked --quiet --bin vbdd -- lint --docs ."}";
      files = "\\.(vlt|rs|md)$";
      pass_filenames = false;
    };
    bdd-fast = {
      enable = true;
      name = "scenarios (cargo test --lib)";
      entry = "${cargoHook "bdd-fast" "cargo test --locked --lib --quiet"}";
      files = "\\.(vlt|rs)$";
      pass_filenames = false;
    };
  };

  enterTest = ''
    check
    check-nix
  '';
}
