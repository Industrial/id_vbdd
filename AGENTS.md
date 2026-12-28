# Agent instructions

id_vbdd is the BDD tree's library and runner, in its own repository: a crate (`id_vbdd`, binary `vbdd`)
and a flake (package, overlay, checks). Apps (id_vatlas, id_vpilot) depend on it for their interaction
models, scenario trees, change files and Drivers. It is part of the set of `id_v*` tools kept on each
other's latest releases by [equilibrium](https://github.com/Industrial/equilibrium).

## Layout

| Path | What |
|------|------|
| `src/model.vlt` | The interaction model: kinds, entries, states, keyframes; the model lint |
| `src/tree.vlt` | Feature, Rule, Scenario, Step; actions, queries, expectations; ids, filters, the outline |
| `src/change.vlt` | Change files: status, expected-fail, the template, `change status` |
| `src/driver.vlt` | The Driver capability and its factory; answers, nodes, selectors, `check` |
| `src/protocol.vlt` | The `--test-driver` NDJSON protocol: commands, answers, dump nodes |
| `src/suite.vlt` | A suite checked as written (problems) and planned (filter, expected-fail) |
| `src/runner.vlt` | Scenarios on fresh drivers, side by side; outcomes |
| `src/coverage.vlt` | Coverage of (entry, state) pairs and keyframes |
| `src/report.vlt` | Per-scenario lines, the summary, the gaps, JUnit XML |
| `src/cli.vlt` | The command line: parse, and execute without touching a disk |
| `src/live.vlt` | The edge: files, stdout, `run_main` and the exit code |
| `src/demo.vlt` | A tiny app with an in-memory Driver and its suite (tests, the bare `vbdd`) |
| `src/lib.rs`, `src/main.rs` | `include!`s of the generated Rust, and the entry point |
| `build.rs` | Compiles `src/*.vlt` into `OUT_DIR` with `voltaic-driver` |
| `bin/coverage` | Line coverage of the generated Rust per `.vlt`, gated at 95% |

## Commands

Run everything through devenv; nothing else is assumed on PATH.

```sh
devenv shell -- check       # fmt, clippy -D warnings, tests under the coverage gate, cargo package
devenv shell -- coverage    # the tests under coverage, a table per .vlt
devenv shell -- check-nix   # alejandra, nix flake check
devenv test                 # both: the CI gate
```

## Rules

- Source is Voltaic (`.vlt`) on id_effect. No hand-written Rust beyond the `include!`s; `rust` blocks
  inside `.vlt` only where Voltaic cannot say it (slice patterns, `json!`, `matches!` with alternatives).
- The interfaces in DESIGN §1–§2 of the BDD plan (model, tree, change files, the Driver capability, the
  `--test-driver` protocol) are shared with other repositories: change them only deliberately, and
  record why.
- Unit coverage stays at 95% or more (`bin/coverage`). Behaviour changes need a test in the `.vlt` they
  touch.
- Voltaic and id_effect are pinned exactly (`=x.y.z`). `Cargo.lock` is committed and is what Nix builds
  from; never hand-edit it.
- Commits are conventional (`feat:`, `fix:`, `chore:` …): equilibrium picks the next version from them.

## Releases

A tag `vX.Y.Z` is a release. equilibrium cuts them: after its own work merges, it opens a release pull
request (`chore(release): vX.Y.Z`: Cargo.toml's version, Cargo.lock, CHANGELOG.md), and once that merges it
pushes the tag. `publish.yml` then checks the tag against Cargo.toml's version, creates the GitHub
Release, attaches the binary, .crate and SBOM, and publishes to crates.io. Consumers pin the tag.
