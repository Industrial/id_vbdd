//! The fixture crate: `calc` with its spec, `sample` with plain tests for `vbdd convert`.

id_vbdd::module!(pub calc);

mod sample {
    include!(concat!(env!("OUT_DIR"), "/sample.rs"));
}
