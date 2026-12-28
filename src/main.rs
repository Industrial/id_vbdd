//! The bare `vbdd`: the demo app's suite on the command line. An app's own `vbdd` is the same
//! one line, with its suite and drivers: `id_vbdd::live::main_with(suite, drivers)`.
fn main() -> std::process::ExitCode {
    id_vbdd::live::start()
}
