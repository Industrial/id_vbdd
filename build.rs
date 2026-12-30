//! Compile the Voltaic sources into `OUT_DIR`, with Voltaic as a library: no `voltaic`
//! binary at build time, so crate2nix's buildRustCrate builds this like any crate.
//! Adapted from Voltaic's `examples/cargo-project/build.rs`.
//!
//! Which sources depend on the features: `e2e` compiles all of `src/*.vlt`; `unit` alone
//! compiles only `src/unit.vlt` (the std-only layer); with no features the crate is the
//! `module!` macro and nothing is compiled. `spec/unit/<m>.vlt`, when present, compiles into
//! `OUT_DIR/spec/unit/`, which `module!` includes inside module `m` under `cfg(test)`.

fn main() {
    #[cfg(any(feature = "e2e", feature = "unit"))]
    voltaic::compile_all();
}

#[cfg(any(feature = "e2e", feature = "unit"))]
mod voltaic {
    use std::path::{Path, PathBuf};

    pub fn compile_all() {
        let out =
            PathBuf::from(std::env::var("OUT_DIR").expect("cargo sets OUT_DIR for a build script"));
        if cfg!(feature = "e2e") {
            compile(Path::new("src"), &out);
            // A `.vlt` added or removed is not covered by the per-file directives.
            println!("cargo::rerun-if-changed=src");
        } else {
            // Only the unit layer: stage it alone, so the e2e sources are not compiled.
            let staged = out.join("unit-src");
            std::fs::create_dir_all(&staged).expect("OUT_DIR is writable");
            std::fs::copy("src/unit.vlt", staged.join("unit.vlt"))
                .expect("src/unit.vlt is readable");
            compile(&staged, &out);
            println!("cargo::rerun-if-changed=src/unit.vlt");
        }
        let spec = Path::new("spec/unit");
        if spec.is_dir() {
            let into = out.join("spec").join("unit");
            std::fs::create_dir_all(&into).expect("OUT_DIR is writable");
            compile(spec, &into);
            println!("cargo::rerun-if-changed=spec/unit");
        }
    }

    fn compile(src: &Path, out: &Path) {
        match voltaic_driver::compile_dir(src, out) {
            Ok(compiled) => {
                for directive in compiled.rerun_directives() {
                    println!("{directive}");
                }
            }
            Err(diagnostics) => {
                eprint!("{}", voltaic_diag::render(&diagnostics, true));
                // Fail here, with the Voltaic error, not later at a missing include!.
                std::process::exit(1);
            }
        }
    }
}
