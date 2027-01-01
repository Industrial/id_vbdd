# Changelog

## 0.4.3

### Fixes and other changes

- chore(deps): bump 3 dependencies to their latest releases (#23) (b15a62c)

## 0.4.2

### Fixes and other changes

- chore(deps): bump id_vcov to v0.2.1 (#20) (cf9d074)

## 0.4.1

### Fixes and other changes

- fix(deps): back to id_effect 0.13.0 (#17) (479b313)
- ci: voltaic fmt --check on src in lint and the pre-commit hooks (#16) (62ee3d6)

## 0.4.0

### Features

- feat: vbdd convert, lint and mutants (#13) (fe5b84b)

## 0.3.1

### Fixes and other changes

- chore(deps): bump id_vcov to v0.2.0 (#11) (e292746)

## 0.3.0

### Features

- feat: the unit layer (id_vbdd::unit) and the module! macro (#8) (a7c3c67)

## 0.2.1

### Fixes and other changes

- chore(deps): bump 3 dependencies to their latest releases (#6) (48a6e60)
- ci: gate .vlt line coverage with id_vcov at 95%, in place of bin/coverage (#4) (a7ff7d6)

## 0.2.0

- A factory's `patience` (ms, default 0): the runner asks a failing `then` again every 100 ms until it
  runs out, and the last answer decides, for apps that answer a little after the act (a daemon, sources
  in real time). Existing factories compile and behave as before.
- A query's failure carries its step's line, like every other step failure.

## 0.1.0

The BDD tree's library and runner, in Voltaic on id_effect:

- The interaction model (`handler`, `event`, `timer`, `animation`, `cli`; states; keyframes) and its lint
  against the ids a source scan finds.
- Feature → Rule → Scenario → typed steps (`given`, `when` naming model ids, `then` with a query and an
  expectation, keyframe assertions); scenario ids `feature/rule/slug`.
- Change files (`proposed`, `accepted`, `implemented`): expected-fail while pending, an unexpected pass
  is an error; `change new` and `change status`.
- The Driver capability (`start`, `stop`, `act`, `query`, `advance`, `snapshot`) and its factory; the
  `--test-driver` JSON protocol; an in-memory demo app and driver.
- The runner: scenarios side by side on fresh drivers; per-scenario report; coverage of (entry, state)
  pairs and keyframes; JUnit XML; a non-zero exit on any gap.
- `vbdd run | coverage | change new | change status | tree`.
- Unit coverage of 99.4% of lines, gated at 95%.
