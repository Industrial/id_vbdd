//! The fixture's Voltaic: `src/*.vlt` into `OUT_DIR`, `spec/unit/*.vlt` into `OUT_DIR/spec/unit/`.

use std::path::Path;

fn main() {
    let out = std::path::PathBuf::from(std::env::var("OUT_DIR").expect("cargo sets OUT_DIR"));
    compile(Path::new("src"), &out);
    println!("cargo::rerun-if-changed=src");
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
            std::process::exit(1);
        }
    }
}
