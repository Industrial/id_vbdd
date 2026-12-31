//! id_vbdd: behaviour-driven tests as typed Voltaic values.
//!
//! The source is Voltaic; `build.rs` compiles `src/*.vlt` into `OUT_DIR`, and these
//! `include!`s and the `module!` macro are the only Rust in the library.
//!
//! - feature `e2e` (default): the BDD tree for apps driven from outside, on id_effect.
//! - feature `unit` (default): the in-process unit layer, [`unit`], std only.
//! - no features: only [`module!`], what an app's `lib.rs` needs outside its tests.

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
pub mod model {
    include!(concat!(env!("OUT_DIR"), "/model.rs"));
}

#[cfg(feature = "e2e")]
pub mod tree {
    include!(concat!(env!("OUT_DIR"), "/tree.rs"));
}

#[cfg(feature = "e2e")]
pub mod change {
    include!(concat!(env!("OUT_DIR"), "/change.rs"));
}

#[cfg(feature = "e2e")]
pub mod driver {
    include!(concat!(env!("OUT_DIR"), "/driver.rs"));
}

#[cfg(feature = "e2e")]
pub mod protocol {
    include!(concat!(env!("OUT_DIR"), "/protocol.rs"));
}

#[cfg(feature = "e2e")]
pub mod suite {
    include!(concat!(env!("OUT_DIR"), "/suite.rs"));
}

#[cfg(feature = "e2e")]
pub mod runner {
    include!(concat!(env!("OUT_DIR"), "/runner.rs"));
}

#[cfg(feature = "e2e")]
pub mod demo {
    include!(concat!(env!("OUT_DIR"), "/demo.rs"));
}

#[cfg(feature = "e2e")]
pub mod coverage {
    include!(concat!(env!("OUT_DIR"), "/coverage.rs"));
}

#[cfg(feature = "e2e")]
pub mod report {
    include!(concat!(env!("OUT_DIR"), "/report.rs"));
}

#[cfg(feature = "e2e")]
pub mod cli {
    include!(concat!(env!("OUT_DIR"), "/cli.rs"));
}

#[cfg(feature = "e2e")]
pub mod live {
    include!(concat!(env!("OUT_DIR"), "/live.rs"));
}

#[cfg(feature = "e2e")]
pub mod ports {
    include!(concat!(env!("OUT_DIR"), "/ports.rs"));
}

#[cfg(feature = "e2e")]
pub mod scan {
    include!(concat!(env!("OUT_DIR"), "/scan.rs"));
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
