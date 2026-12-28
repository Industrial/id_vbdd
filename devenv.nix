# The development environment, for people and agents alike.
#
#   devenv shell              a shell with the toolchain; installs the git hooks, runs none
#   devenv shell -- CMD       one command with the toolchain, no interactive shell
#   devenv shell -- coverage  the tests under coverage, a table per .vlt, the 95% gate
#   devenv test               the gate CI runs: `check`, then `check-nix`
#
# The gate is split so a quick loop needs no Nix build: `check` is cargo only,
# `check-nix` builds the flake's checks (the package with its tests).
{pkgs, ...}: {
  languages.rust.enable = true;

  packages = [
    pkgs.alejandra
    pkgs.gitleaks
    pkgs.gh
    # Line coverage (`coverage`, bin/coverage): nixpkgs' rustc has the profiler
    # runtime, and llvm-cov/llvm-profdata must come from its own LLVM.
    pkgs.cargo-llvm-cov
  ];

  env.LLVM_COV = "${pkgs.rustc.llvm}/bin/llvm-cov";
  env.LLVM_PROFDATA = "${pkgs.rustc.llvm}/bin/llvm-profdata";

  scripts = {
    check.exec = ''
      set -euo pipefail
      cargo fmt --check
      cargo clippy --locked --all-targets -- -D warnings
      # The tests, run once: under coverage with its gate (bin/coverage), or
      # plain with CHECK_COVERAGE=0 (CI's devenv job; its coverage job gates).
      if [ "''${CHECK_COVERAGE:-1}" = 0 ]; then
        cargo test --locked
      else
        bin/coverage
      fi
      cargo package --locked --allow-dirty --quiet
    '';
    coverage.exec = ''
      exec bin/coverage "$@"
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
  };

  enterTest = ''
    check
    check-nix
  '';
}
