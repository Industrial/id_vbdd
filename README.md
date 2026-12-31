# id_vbdd

Behaviour-driven tests as typed Voltaic values: end to end on id_effect, and in-process with no dependencies
([the unit layer](#the-unit-layer)).

An app describes **every way into it** (its interaction model), writes **Feature → Rule → Scenario → Step**
trees against that model, and records new work as **change files**. `vbdd` runs the scenarios side by side
on a Driver the app provides, judges each against its change's status, reports per scenario, measures
**coverage of the model**, writes JUnit XML, and exits non-zero on any gap.

## Install

```sh
cargo install id_vbdd                       # the bare `vbdd` (the demo suite) and the tools
nix run github:Industrial/id_vbdd -- --help  # the same, from the flake
```

An app depends on the crate (see [Library](#library)); its own `vbdd` is one line of Rust.

## Usage

### CLI

```
vbdd run [--filter ID] [--mode headless|window] [--jobs N] [--junit PATH]
vbdd coverage [--mode headless|window] [--jobs N] [--junit PATH]
vbdd change new SLUG [--changes DIR]
vbdd change status
vbdd tree
vbdd convert FILE...
vbdd lint [--vlt-only] [--docs] [DIR]
vbdd mutants --run CMD [--sample N] [--seed S] [--cov JSON] [--include GLOB] [--min PCT]
```

The runner commands are described under [The runner](#the-runner), the tools under
[The tools](#the-tools-convert-lint-mutants). `vbdd --help` prints the same; a scenario in
`spec/unit/cli.vlt` checks that every flag it names is in this README.

### Library

The sections below: the concepts, the Driver capability an app implements, the runner, using it
from an app, and the unit layer.

### Concepts

- **Interaction model** (`spec/model.vlt`): one entry per way in. Kinds: `handler` (click, key, wheel,
  drag, drop, input), `event` (a graph event or API request), `timer`, `animation`, `cli`. Each entry has
  a stable id, its source (`file:fn`), the states it applies in, and an animation's keyframes.
- **Tree**: Feature → Rule → Scenario → Steps. A step is a typed value:
  - `given_fixture "busy"`: the fixture the app starts from (default: `default`); `given_act a`: an act
    that sets the scene and exercises nothing;
  - `when "counter.inc" (click "#inc")`: an act and the model entry it exercises (`when_in id state a` for
    an entry with states, `when_all hits a` for several);
  - `then dump (text "#count" "1")`: a query and what its answer must satisfy (`then_frame entry frame q e`
    also asserts an animation keyframe).

  A scenario's id is `feature/rule/slug`.
- **Change file** (`changes/NNNN-slug.vlt`): `id, title, why, adds, modifies, removes, status`. While a
  change is `proposed` or `accepted`, the scenarios it adds or modifies run **expected-fail**: one that
  passes is an error, because a test that passes before the work is done proves nothing. Once
  `implemented`, they must pass, and the scenarios it removes must be gone.
- **Coverage**: the targets are every entry without states, every (entry, state) pair, and every keyframe.
  A target is covered when a scenario that **passed** names it (`when` for entries, `then_frame` for
  keyframes). Expected failures cover nothing. The bar is 100%.

### The Driver capability

What a test can do to an app; each app implements it (`src/driver.vlt`):

```voltaic
pub class Driver
  start : &Self -> Fixture -> Effect () DriverError     -- the fixture's name, and the mode (headless | window)
  stop : &Self -> Effect () DriverError
  act : &Self -> Action -> Effect () DriverError        -- click, key, type, wheel, drag, drop, CLI call, inject
  query : &Self -> Query -> Effect Answer DriverError   -- the dump, the last CLI output, a CLI run, graph facts
  advance : &Self -> u64 -> Effect () DriverError       -- the injected clock
  snapshot : &Self -> String -> Effect () DriverError   -- the pixels, written to a path

pub class DriverFactory
  open : &Self -> Effect Drive DriverError              -- a fresh driver per scenario
  parallel : &Self -> usize                             -- how many scenarios may run at once
  patience : &Self -> u64                               -- ms a failing `then` is asked again (default 0: once)
  patience it = 0
```

An app that changes on its own (a daemon, sources in real time) answers a query a little after the act
that caused it. Its factory's `patience` makes the runner ask a failing `then` again every 100 ms until
the patience runs out; the last answer decides. With the default of 0 a `then` is asked once.

`Drivers` (the factory) is the runner's id_effect capability (`caps!(Drivers)`). `src/protocol.vlt` speaks
the `--test-driver` newline-delimited JSON protocol (commands out, `{"ok":…}` answers and dumps in), for an
app whose Driver talks to a `--test-driver` process. `src/demo.vlt` is a complete small example: an
in-memory app, its driver and factory, its model, tree and changes.

### The runner

- `run`: every scenario (or those under `--filter`: a feature, `feature/rule`, or one id), side by side
  (`--jobs`, else the factory's `parallel`), each on its own driver: start on its fixture, the steps in
  order (the first failure ends it), stop (always). Then the per-scenario report (`PASS`, `FAIL`, `XFAIL`,
  `XPASS`), the coverage, and the JUnit file (default `target/vbdd/junit.xml`). It exits non-zero on any
  gap: a problem in the suite as written (an id named twice, a `when` naming an entry or state the model
  lacks, a keyframe that is not the animation's, a change naming a missing scenario), a failure, an
  unexpected pass, or (on a whole run) an uncovered target.
- `coverage`: the same run, reported as the model's coverage per kind and the targets not covered.
- `change new SLUG`: writes `changes/NNNN-SLUG.vlt` (one past the highest number; `--changes DIR` for
  another directory), proposed.
- `change status`: every change, and where each scenario it names stands.
- `tree`: the features, rules, scenarios and steps.

The bare `vbdd` binary runs the demo suite. An app's own `vbdd` is one line of Rust over its suite and
driver factory:

```rust
fn main() -> std::process::ExitCode {
    id_vbdd::live::main_with(my_app::spec::suite(), my_app::spec::drivers())
}
```

### Using it from an app

```toml
[dependencies]
id_vbdd = "0.4"
```

id_vbdd pins `id_effect = "=0.14.0"`; an app that patches id_effect to a git revision
(`[patch.crates-io]`) gets id_vbdd on the same revision, so the types unify.

Write the model, the tree and the changes as Voltaic values and compile them with the app's other
sources (a second `voltaic_driver::compile_dir` over `spec/` in `build.rs`, or `src/spec_*.vlt`):

```voltaic
import id_vbdd::model::{Model, animation, handler, in_states, model_of, timer}
import id_vbdd::tree::{Feature, click, dump, feature, rule, scenario, text, then, when}

pub model : Model
model =
  toggle = in_states (handler "panel.toggle" "src/ui.vlt:on_key") (&["open", "closed"])
  model_of $ [handler "counter.inc" "src/ui.vlt:on_click", toggle, timer "autosave" "src/save.vlt:tick"].to_vec ()

pub features : Vec Feature
features =
  once = scenario "once" "One click shows 1" ([when "counter.inc" (click "#inc"), then dump (text "#count" "1")].to_vec ())
  [feature "counter" "The counter" ([rule "inc" "Clicking + adds one" ([once].to_vec ())].to_vec ())].to_vec ()
```

`id_vbdd::model::lint model found_ids` compares the model with the ids a source scan found, for the app's
own lint (missing and stale entries).

### The unit layer

`id_vbdd::unit` (feature `unit`, std only, no id_effect) runs scenarios **inside** the crate under test,
from `cargo test`, over a typed world. A src module `m`'s scenarios live in `spec/unit/m.vlt`; the
app's `build.rs` compiles that directory with its **own** Voltaic (any version) into
`OUT_DIR/spec/unit/`, and `id_vbdd::module!` includes it inside `m` under `cfg(test)`, so a spec reaches
`m`'s private items with `import super::{…}` and nothing is made `pub` for the tests' sake.

```toml
[dependencies]
# The module! macro only: no dependencies, no build script work.
id_vbdd = { version = "0.4", default-features = false }

[dev-dependencies]
id_vbdd = { version = "0.4", default-features = false, features = ["unit"] }
```

```rust
// build.rs, after src/: the specs, into OUT_DIR/spec/unit/
std::fs::create_dir_all(out.join("spec/unit")).unwrap();
compile("spec/unit", &out.join("spec/unit"));

// src/lib.rs: in place of `pub mod parse { include!(…) }`
id_vbdd::module! {
    /// Parsing numbers.
    pub parse
}
```

```voltaic
-- spec/unit/parse.vlt
import super::{parse, digits}

@derive Debug Clone Default
pub data W
  pub text String
  pub got  (Option (Result u32 String))

pub suite : Suite W
suite = feature "parse" "Numbers from text" ([
  rule "ok" "digits parse" ([
    outline "digits" "the number is the digits'" ([("7", 7), (" 42 ", 42)]) (\row -> [
      having "the text" (move \w -> W { text = row.0.to_string (), ...w }),
      when "it is parsed" (\w -> W { got = Some (parse (&w.text)), ...w }),
      then "it is the row's number" (move \w -> eq (w.got.clone ()) (Some (Ok row.1)))
    ]),
  ]),
  scenario "word" "a word is refused" ([
    having "a word" (\w -> W { text = "seven".to_string (), ...w }),
    when "it is parsed" (\w -> W { got = Some (parse (&w.text)), ...w }),
    then "it says why" (\w -> err_has (&w.got.clone ().unwrap ()) "not a number")
  ]),
])
```

- **The world** is the spec's own record, named `W` (or `module!(pub m, world = X)`), with `Debug`,
  `Clone` and `Default`. Each scenario starts from `W::default ()`.
- **Steps:** `having` sets the scene, `when` acts (the one step that calls the code under test),
  `when_try` acts and may refuse (`Err` fails the scenario), `then` checks. `module!` defines these four
  typed to `W`, so lambdas need no annotations (rustc cannot infer them through a generic step); every
  other name in `id_vbdd::unit` is in scope without an import. (`given` is a reserved word in
  Voltaic 3, hence `having`.)
- **The tree:** `feature slug title ([…])`, `rule slug title ([…])`, `scenario slug title ([steps])`,
  ids `feature/rule/slug`. Lists are array literals in parentheses.
- **Outlines** take typed rows: `outline slug title ([rows]) (\row -> [steps])` gives `slug#1`,
  `slug#2`, … titled with the row's Debug; `outline_named` takes `(name, row)` pairs for `slug#name`.
- **Checks** return `Check = Result () Failure` (expected and actual as Debug text): `eq actual expected`,
  `ne`, `is_true`, `is_false`, `ok`, `err`, `err_has`, `some`, `none`, `contains`, `lacks`, `len`,
  `matches value "what" pred`, `all ([checks])`, `fail "why"`.
- **Running:** one libtest test per module, `m::spec::scenarios`, calls `check (&suite ())`: a
  `PASS id` / `FAIL id: step: why` line per scenario, and a panic listing the failures. A panic in any
  step fails that step's scenario (the others still run). `VBDD_SCENARIO=<glob>` runs only the ids it
  selects (`*` matches anything; without `*` the whole id or a prefix ending in `/`);
  `VBDD_JUNIT=<dir>` writes `<dir>/<feature>.xml`.
- **Coverage** is `cargo llvm-cov` over these tests, as for any test; the scenarios are what covers `src/`.

id_vbdd tests itself this way: every module with behaviour has its `spec/unit/<m>.vlt`, run through
`module!` like an app's, and there is no `test` block in the tree (`vbdd lint --docs` passes on it, in
`check` and CI). The one exception is `tests/negative.rs`, the negative control for `check` itself: a
`check` that never failed would pass every scenario, so a plain libtest test shows that a failing suite
fails it. `vbdd lint` allows that file only in the crate that defines `module!`.

### The tools: convert, lint, mutants

```
vbdd convert src/<m>.vlt…
vbdd lint [--vlt-only] [--docs] [DIR]
vbdd mutants --run CMD [--cov target/cov.json] [--include GLOB] [--sample 20] [--seed 0] [--min PCT]
```

- `convert` moves a module's `test` blocks into `spec/unit/<m>.vlt`, as they were: each becomes a
  `raw` scenario (one `when`, "the test as it was") in a rule `converted`, its body a helper
  `raw_N : ()`. The `@cfg test` items the tests use move with them, the src names they use come in
  through `import super::{…}`, and the module's `mod m { include!(…) }` in `src/lib.rs` (or
  `main.rs`) becomes `id_vbdd::module!`. Text level: indentation blocks, `"""` blocks skipped,
  braces in strings kept. A module with no tests is left alone, so a rerun is a no-op. A test that
  cannot be read (an unclosed title, no body, a `@cfg test` with nothing after it, a block never
  closed) or a spec already there exits **2** and writes nothing.
- `lint` walks DIR (default `.`, hidden directories, `target`, `result` and `node_modules`
  skipped) and prints each finding as `path:line: rule: text`, exiting 1 if there is any:
  `test-block` (a `test "…"` in `.vlt` or `.vlt.md`), `rust-test` (`#[test]`, `#[tokio::test]`;
  not in `module!`'s own glue), `raw-scenario` (a converted test still to be rewritten as
  having/when/then), `no-when` / `no-then` (a scenario or outline in `suite` that never acts or
  never checks), `dead-spec` (a `spec/unit/<m>.vlt` no `module!(m)` wires). `--vlt-only` leaves
  `.rs` files alone; `--docs` also asks for a `-- |` doc comment on every `pub` or `export` line of
  product `.vlt` (not `spec/`, `changes/`, `tests/`), `undocumented`, and finds a template's fill
  marker (an HTML comment holding the word `fill`) left in Markdown, `doc-fill`. id_vbdd's own
  `tests/negative.rs` is the one `rust-test` it lets off (see the unit layer).
- `mutants` reads id_vcov's `--format json` report, makes every mutation of every covered `.vlt`
  line (`==`/`!=`, `<`/`<=`, `>`/`>=` and back, `&&`/`||`, `true`/`false`, `+`/`-`; the first use in
  code, not in strings or comments or `"""` blocks), draws `--sample` of them with SplitMix64 from
  `--seed` (the same seed, the same mutants), runs `--run` (`sh -c`, so the caller's wrapper goes
  in it) once on the untouched source, which must pass, then once per mutant: `KILLED` (it
  failed), `SURVIVED` (it passed: no scenario saw the change; the mutated line is shown) or
  `UNCOMPILABLE` (a build error). Each mutant is written and put back inside an id_effect
  `acquire_use_release`, so the source is restored however the run ends, Ctrl-C included (exit
  130); a file that cannot be put back stops the run as a defect. `--min PCT` fails the run when
  fewer than PCT% of the mutants that built were killed.

`devenv shell -- tools-e2e` runs all three on `fixtures/crate`, a crate as an app has it
(`fixtures/e2e.sh`): the converted spec builds and passes, a mutant of a checked line is killed and
one behind a vacuous `then` survives, and an interrupted run leaves the source as it was.

## Configuration

- **Features:** `e2e` (default; the BDD tree, the runner and the tools, on id_effect), `unit` (default;
  the unit layer, std only), none (the `module!` macro only).
- **Environment** (unit layer): `VBDD_SCENARIO=<glob>` runs only the scenario ids it selects;
  `VBDD_JUNIT=<dir>` writes `<dir>/<feature>.xml`.
- **Driver factory:** `parallel` (how many scenarios at once, overridden by `--jobs`) and `patience`
  (ms a failing `then` is asked again).
- **Files:** `changes/` (the change files, `--changes DIR` for `change new`), `target/vbdd/junit.xml`
  (the JUnit file, `--junit PATH`), `coverage.toml` (`min`, the coverage gate's minimum).

## Examples

```sh
vbdd run                                   # the demo suite: 9 passed, 1 expected-fail, coverage 100%
vbdd run --filter counter/inc --jobs 1     # one rule, one at a time
vbdd change new reset-counter              # changes/0003-reset-counter.vlt, proposed
vbdd convert src/parse.vlt                 # parse's test blocks to spec/unit/parse.vlt as raw scenarios
vbdd lint --docs .                         # every forbidden form of test, and missing docs
vbdd mutants --run 'cargo test -q' --cov target/cov.json --sample 20 --seed 14 --min 90
```

An app's suite and driver, end to end, are in `src/demo.vlt`; a spec of the unit layer in
`spec/unit/parse.vlt` form is above, and id_vbdd's own `spec/unit/*.vlt` are more.

## Unit coverage

`devenv shell -- coverage` runs the tests under cargo-llvm-cov with its default filename filter off,
because Voltaic's generated Rust lives in the target directory, and hands the lcov to
[id_vcov](https://github.com/Industrial/id_vcov), shared with the other id_v repositories. id_vcov puts
each generated line back on its `.vlt` line through Voltaic's source map, leaves test code out, counts a
`.vlt` line only when every generated line behind it ran, and fails under `min` in `coverage.toml`
(**98%**; it may only rise, and nothing can be excluded). The table is shown in CI's job summary. It is
98.9% (1546 of 1563 lines), all of it from the scenarios (and `tests/negative.rs`); what is left is
`main.rs`, the lines that read the process's own arguments, `runner::steps_on`, which nothing calls
yet, and a few refusals in `convert`.

## Development

```sh
devenv shell -- check       # fmt, clippy -D warnings (missing_docs too), tests, cargo package, lint (voltaic fmt --check on src, vbdd lint --docs)
devenv shell -- coverage    # cargo llvm-cov, then id_vcov check against coverage.toml
devenv shell -- tools-e2e   # convert, lint and mutants on fixtures/crate
devenv shell -- check-nix   # alejandra, nix flake check
devenv test                 # check and check-nix: the CI gate
```

## Releases

Releases are tags `vX.Y.Z`, cut by equilibrium's release pull request; `publish.yml` makes the GitHub
Release with the binary, .crate, SBOM and provenance, and publishes to crates.io.
