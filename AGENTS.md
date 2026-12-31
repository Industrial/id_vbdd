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
| `src/unit.vlt` | The unit layer (feature `unit`, std only): typed world, steps, outlines, checks, `check` |
| `src/scan.vlt` | Text scanning for the tools: code masks, `"""` blocks, indentation blocks, names |
| `src/convert.vlt` | `vbdd convert`: test blocks to a raw spec, and the `module!` wiring |
| `src/lint.vlt` | `vbdd lint`: the forbidden forms of test, missing docs, dead specs |
| `src/ports.vlt` | The `Workspace` capability `mutants` runs on (read, write, run) |
| `src/mutants.vlt` | `vbdd mutants`: operators, the seeded draw, mutate-and-restore, the report; the in-memory workspace |
| `spec/unit/<m>.vlt` | Each module's scenarios (having / when / then), included in `m` by `module!` like an app's; they reach private items with `import super::{…}` |
| `tests/negative.rs` | The negative control for `unit::check` (a failing suite fails it): the one libtest test, let off by `vbdd lint` in this crate only |
| `fixtures/crate/`, `fixtures/e2e.sh` | A crate as an app has it, and the tools run on it (`devenv shell -- tools-e2e`) |
| `src/lib.rs`, `src/main.rs` | `include!`s of the generated Rust, the `module!` macro, and the entry point |
| `build.rs` | Compiles `src/*.vlt` (by feature) and `spec/unit/*.vlt` into `OUT_DIR` with `voltaic-driver` |
| `coverage.toml` | `min = N`, the coverage gate's minimum; nothing else is allowed in it |

## Commands

Run everything through devenv; nothing else is assumed on PATH.

```sh
devenv shell -- check       # fmt, clippy -D warnings (missing_docs too), tests, cargo package, lint
devenv shell -- lint        # voltaic fmt --check on src, vbdd lint --docs on this repository
devenv shell -- tools-e2e   # convert, lint and mutants on fixtures/crate
devenv shell -- coverage    # cargo llvm-cov, then id_vcov check against coverage.toml
devenv shell -- check-nix   # alejandra, nix flake check
devenv test                 # both: the CI gate
```

## Coverage

Line coverage of the `.vlt` source is gated in CI (the `coverage` job, run by
[id_vcov](https://github.com/Industrial/id_vcov) at the pin of flake.nix's
`id_vcov` input) at the ratchet value in `coverage.toml` (`min = N`, nothing else).
There are no exclusions and none may be added: no ignore comments, no exclude list,
no path filter. A path without a test seam gets a capability with a live and an
in-memory implementation, not an exception. The value may only rise.

## Rules

- Source is Voltaic (`.vlt`) on id_effect (the unit layer: std only). No hand-written Rust beyond the `include!`s and the `module!` macro; `rust` blocks
  inside `.vlt` only where Voltaic cannot say it (slice patterns, `json!`, `matches!` with alternatives).
- The interfaces in DESIGN §1–§2 of the BDD plan (model, tree, change files, the Driver capability, the
  `--test-driver` protocol) are shared with other repositories: change them only deliberately, and
  record why.
- Every test is a scenario: a behaviour change gets one in `spec/unit/<m>.vlt` of the module it touches
  (having / when / then; `outline` for tables). No `test` blocks, no `#[test]` (only `tests/negative.rs`),
  no `raw` scenarios: `vbdd lint --docs` (in `check`, CI's `lint` job and the pre-commit hook) refuses them.
- `src/*.vlt` is as `voltaic fmt` (3.1.0, the devenv's) leaves it: `lint` and the pre-commit hook check it.
  Specs are not formatted (voltaic fmt 3.1.0 puts a whole suite on one line).
- Every `pub` item, field and variant has a `-- |` doc comment (`vbdd lint --docs`, and rustc's
  `missing_docs` under clippy `-D warnings`).
- In a spec, the e2e tree's `feature`, `rule`, `scenario`, `when`, `then`, `outline`, `contains`, `lacks` and
  `crate::suite::Suite` clash with the unit layer's names: call them by path (`crate::tree::scenario`), never
  import them.
- Unit coverage stays at 95% or more (`coverage.toml`), from the scenarios.
- Voltaic and id_effect are pinned exactly (`=x.y.z`). `Cargo.lock` is committed and is what Nix builds
  from; never hand-edit it.
- Commits are conventional (`feat:`, `fix:`, `chore:` …): equilibrium picks the next version from them.

## Releases

A tag `vX.Y.Z` is a release. equilibrium cuts them: after its own work merges, it opens a release pull
request (`chore(release): vX.Y.Z`: Cargo.toml's version, Cargo.lock, CHANGELOG.md), and once that merges it
pushes the tag. `publish.yml` then checks the tag against Cargo.toml's version, creates the GitHub
Release, attaches the binary, .crate and SBOM, and publishes to crates.io. Consumers pin the tag.
