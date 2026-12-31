#!/usr/bin/env bash
# The tools on a real crate: fixtures/crate copied to a scratch directory, then
#   convert: sample's 5 tests become a spec that builds and passes, src keeps no test block, a
#            rerun changes nothing, and a parse failure exits 2 and changes nothing;
#   lint:    the converted spec is flagged: its raw scenarios are still to be rewritten;
#   mutants: on id_vcov's report, calc's checked line is killed and its vacuous line survives,
#            the same seed draws the same mutants, and Ctrl-C mid-run puts the source back.
# Usage: VBDD=path/to/vbdd fixtures/e2e.sh   (devenv shell -- tools-e2e builds vbdd and runs it)
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
vbdd=${VBDD:?VBDD must name the vbdd binary}
work=$(mktemp -d "${TMPDIR:-/tmp}/vbdd-e2e.XXXXXX")
trap 'rm -rf "$work"' EXIT

step() { printf '\n== %s\n' "$*"; }
die() {
    printf 'e2e: %s\n' "$*" >&2
    exit 1
}
sums() { find src spec -type f -print0 | sort -z | xargs -0 sha256sum; }

# Its own target directory: the fixture builds id_vbdd with other features, and its coverage
# data must not mix with the repository's.
export CARGO_TARGET_DIR="$work/target"
cp -r "$repo/fixtures/crate/." "$work/"
cd "$work"
sed "s|@ID_VBDD@|$repo|g" Cargo.toml.in >Cargo.toml
rm Cargo.toml.in
mv src/sample.vlt.in src/sample.vlt
cp "$repo/Cargo.lock" Cargo.lock

step "before: sample's test blocks run as plain tests"
[ "$(grep -c '^test "' src/sample.vlt)" = 5 ] || die "the fixture should have 5 test blocks"
cargo test -q 2>&1 | tee target-before.txt
grep -q "test result: ok. 6 passed" target-before.txt || die "sample's 5 tests and calc's scenarios should pass before"

step "convert: vbdd convert src/sample.vlt"
"$vbdd" convert src/sample.vlt
[ "$(grep -c '^test "' src/sample.vlt || true)" = 0 ] || die "src/sample.vlt still has test blocks"
[ -f spec/unit/sample.vlt ] || die "no spec/unit/sample.vlt"
grep -q 'id_vbdd::module!(sample);' src/lib.rs || die "src/lib.rs does not wire sample with module!"
cargo test -q -- --nocapture 2>&1 | tee target-after.txt
[ "$(grep -c 'PASS sample/converted/' target-after.txt)" = 5 ] || die "the 5 converted scenarios should pass"
grep -q 'FAIL ' target-after.txt && die "a scenario failed"

step "convert again: nothing to move, nothing changed"
sums >before.sum
"$vbdd" convert src/sample.vlt | tee again.txt
grep -q "no tests to move" again.txt || die "a rerun should have nothing to move"
sums | diff before.sum - || die "a rerun changed files"

step "convert a module that does not parse: exit 2, nothing changed"
printf -- '-- | One.\npub one : i64\none = 1\n\ntest "never closed\n  assert! \\-> one () == 1\n' >src/broken.vlt
printf 'mod broken {\n    include!(concat!(env!("OUT_DIR"), "/broken.rs"));\n}\n' >>src/lib.rs
sums >before.sum
code=0
"$vbdd" convert src/broken.vlt 2>refused.txt || code=$?
cat refused.txt
[ "$code" = 2 ] || die "a parse failure should exit 2, not $code"
grep -q "cannot read this test's title" refused.txt || die "the refusal should say why"
sums | diff before.sum - || die "a refused convert changed files"
rm src/broken.vlt
head -n -3 src/lib.rs >lib.rs.tmp && mv lib.rs.tmp src/lib.rs

step "lint: the converted spec's raw scenarios are found"
code=0
"$vbdd" lint . | tee lint.txt || code=$?
[ "$code" = 1 ] || die "lint should find the raw scenarios (exit 1), not $code"
[ "$(grep -c ': raw-scenario: ' lint.txt)" = 5 ] || die "lint should find 5 raw scenarios"

step "coverage: cargo llvm-cov, then id_vcov's JSON"
cargo llvm-cov --no-report -q
cargo llvm-cov report --no-default-ignore-filename-regex \
    --ignore-filename-regex '/rustc/|/\.cargo/(registry|git)/|/nix/store/' \
    --lcov --output-path cov.lcov
id_vcov report --lcov cov.lcov --format json >cov.json

step "mutants: calc's checked line is killed, its vacuous line survives"
cp src/calc.vlt calc.orig
"$vbdd" mutants --run "cargo test -q" --cov cov.json --include '*calc.vlt' | tee mutants.txt
grep -Eq '^KILLED +[^ ]*calc.vlt:3 ' mutants.txt || die "the mutant of even (line 3) should be killed"
grep -Eq '^SURVIVED +[^ ]*calc.vlt:7 ' mutants.txt || die "the mutant of positive (line 7) should survive"
cmp calc.orig src/calc.vlt || die "calc.vlt was not put back"

step "mutants: the same seed draws the same mutants"
"$vbdd" mutants --run "cargo test -q" --cov cov.json --include '*calc.vlt' --sample 1 --seed 5 | grep -E '^(KILLED|SURVIVED|UNCOMPILABLE)' >draw1.txt
"$vbdd" mutants --run "cargo test -q" --cov cov.json --include '*calc.vlt' --sample 1 --seed 5 | grep -E '^(KILLED|SURVIVED|UNCOMPILABLE)' >draw2.txt
cat draw1.txt
diff draw1.txt draw2.txt || die "the same seed drew different mutants"

step "mutants: Ctrl-C while a mutant runs puts the source back"
rm -f .untouched-ran
slow='if [ -e .untouched-ran ]; then sleep 20; else touch .untouched-ran; fi'
setsid "$vbdd" mutants --run "$slow" --cov cov.json --include '*calc.vlt' --sample 1 >interrupt.txt 2>&1 &
pid=$!
for _ in $(seq 1 100); do
    cmp -s calc.orig src/calc.vlt || break
    sleep 0.1
done
cmp -s calc.orig src/calc.vlt && die "the mutant was never written"
kill -INT -- "-$pid"
code=0
wait "$pid" || code=$?
cat interrupt.txt
echo "exit $code"
cmp calc.orig src/calc.vlt || die "calc.vlt was not put back after Ctrl-C"
[ "$code" = 130 ] || die "an interrupted run should exit 130, not $code"

step "e2e: all passed"
