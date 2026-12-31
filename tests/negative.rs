//! The negative control for `id_vbdd::unit::check`: a failing suite must fail it.
//!
//! The scenarios cannot show this themselves: every `module!` runs its scenarios through
//! `check`, so a `check` that never failed would pass them all. This is therefore the one
//! libtest test in id_vbdd. `vbdd lint` allows `tests/negative.rs` only in the crate whose
//! src/lib.rs defines `module!` (this one), and nowhere else.
#![cfg(feature = "unit")]

use id_vbdd::unit::{Suite, check, check_with, fail, feature, run, scenario, then};
use std::panic::{AssertUnwindSafe, catch_unwind};

fn failing() -> Suite<u8> {
    feature(
        "neg",
        "negative",
        [scenario(
            "no",
            "fails",
            [then("never", |_: &u8| fail("no"))],
        )],
    )
}

#[test]
fn a_failing_suite_fails_check() {
    let s = failing();
    assert_eq!(run(&s, None)[0].failure, Some("then never: no".to_string()));
    assert!(catch_unwind(AssertUnwindSafe(|| check(&s))).is_err());
    assert!(check_with(&s, None, None).is_err());
}
