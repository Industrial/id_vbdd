//! id_vbdd: behaviour-driven tests as typed Voltaic values.
//!
//! The source is Voltaic; `build.rs` compiles `src/*.vlt` into `OUT_DIR`, and these
//! `include!`s and the `module!` macro are the only Rust in the library.
//!
//! - feature `e2e` (default): the BDD tree for apps driven from outside, on id_effect.
//! - feature `unit` (default): the in-process unit layer, [`unit`](mod@unit), std only.
//! - no features: only [`module!`], what an app's `lib.rs` needs outside its tests.

#![warn(missing_docs)]

/// A src module with its unit spec: `id_vbdd::module!(pub cli);` is
///
/// ```text
/// pub mod cli {
///     include!(concat!(env!("OUT_DIR"), "/cli.rs"));
///     #[cfg(test)]
///     mod spec {
///         use id_vbdd::unit::*;
///         include!(concat!(env!("OUT_DIR"), "/spec/unit/cli.rs"));
///         // having, when, when_try, then: id_vbdd::unit's, typed to the spec's world W
///         #[test]
///         fn scenarios() { id_vbdd::unit::check(&suite()); }
///     }
/// }
/// ```
///
/// The spec, `spec/unit/cli.vlt`, is compiled by the app's own build.rs into
/// `OUT_DIR/spec/unit/cli.rs`, so it reaches `cli`'s private items with `import super::{…}`.
/// It defines the world (`W`, or the type named by `world = X`) and `pub suite : Suite W`.
/// The step shims are typed to the world because rustc cannot infer a lambda's parameter
/// through a generic step. Attributes (doc comments) before the visibility go on the module.
///
/// An app depends on id_vbdd twice: `default-features = false` in `[dependencies]` (the
/// macro, nothing else) and with `features = ["unit"]` in `[dev-dependencies]`.
#[macro_export]
macro_rules! module {
    ($(#[$attr:meta])* $vis:vis $m:ident) => {
        $crate::module!($(#[$attr])* $vis $m, world = W);
    };
    ($(#[$attr:meta])* $vis:vis $m:ident, world = $w:ty) => {
        $(#[$attr])*
        $vis mod $m {
            include!(concat!(env!("OUT_DIR"), "/", stringify!($m), ".rs"));

            #[cfg(test)]
            mod spec {
                #[allow(unused_imports)]
                use $crate::unit::*;

                include!(concat!(env!("OUT_DIR"), "/spec/unit/", stringify!($m), ".rs"));

                #[allow(dead_code)]
                fn having(title: &str, f: impl 'static + Fn($w) -> $w) -> $crate::unit::Step<$w> {
                    $crate::unit::having(title, f)
                }

                #[allow(dead_code)]
                fn when(title: &str, f: impl 'static + Fn($w) -> $w) -> $crate::unit::Step<$w> {
                    $crate::unit::when(title, f)
                }

                #[allow(dead_code)]
                fn when_try(
                    title: &str,
                    f: impl 'static + Fn($w) -> Result<$w, String>,
                ) -> $crate::unit::Step<$w> {
                    $crate::unit::when_try(title, f)
                }

                #[allow(dead_code)]
                fn then(
                    title: &str,
                    f: impl 'static + Fn(&$w) -> $crate::unit::Check,
                ) -> $crate::unit::Step<$w> {
                    $crate::unit::then(title, f)
                }

                #[test]
                fn scenarios() {
                    $crate::unit::check(&suite());
                }
            }
        }
    };
}

#[cfg(feature = "unit")]
module! {
    /// The unit layer: scenarios over a typed world, run in-process by libtest (no id_effect).
    pub unit
}

#[cfg(feature = "e2e")]
module! {
    /// The interaction model: every way into an app, one entry each.
    pub model
}

#[cfg(feature = "e2e")]
module! {
    /// The e2e tree: Feature, Rule, Scenario and typed steps (acts, queries, expectations).
    pub tree
}

#[cfg(feature = "e2e")]
module! {
    /// Change files: `changes/NNNN-slug.vlt`, and the expected-fail scenarios of pending ones.
    pub change
}

#[cfg(feature = "e2e")]
module! {
    /// The Driver capability: what a test can do to an app, and the checks of its answers.
    pub driver
}

#[cfg(feature = "e2e")]
module! {
    /// The `--test-driver` protocol: newline-delimited JSON commands and answers.
    pub protocol
}

#[cfg(feature = "e2e")]
module! {
    /// A suite: an app's model, tree and changes, checked against each other and planned.
    pub suite
}

#[cfg(feature = "e2e")]
module! {
    /// The runner: each planned scenario on a fresh driver, side by side, judged against its change.
    pub runner
}

#[cfg(feature = "e2e")]
module! {
    /// A tiny app, its in-memory Driver and its suite: the reference for an app's own.
    pub demo
}

#[cfg(feature = "e2e")]
module! {
    /// e2e coverage of the interaction model: targets, gaps, counts per kind.
    pub coverage
}

#[cfg(feature = "e2e")]
module! {
    /// What a run says: a line per scenario, the summary, the gaps, the JUnit file.
    pub report
}

#[cfg(feature = "e2e")]
module! {
    /// The command line: parsed, and each command decided without touching a disk.
    pub cli
}

#[cfg(feature = "e2e")]
module! {
    /// The program edge: arguments in, files written, the report out, the exit code.
    pub live
}

#[cfg(feature = "e2e")]
/// The capabilities the tools' effects go through: the workspace `vbdd mutants` changes.
pub mod ports {
    include!(concat!(env!("OUT_DIR"), "/ports.rs"));
}

#[cfg(feature = "e2e")]
module! {
    /// Reading Voltaic text: strings, comments, `"""` blocks and argument ends, for the tools.
    pub scan
}

#[cfg(feature = "e2e")]
module! {
    /// `vbdd convert`: a module's `test` blocks moved to its unit spec as raw scenarios.
    pub convert
}

#[cfg(feature = "e2e")]
module! {
    /// `vbdd lint`: the forms of test the BDD rules forbid.
    pub lint
}

#[cfg(feature = "e2e")]
module! {
    /// `vbdd mutants`: covered lines mutated, the scenarios run, the source put back.
    pub mutants
}
