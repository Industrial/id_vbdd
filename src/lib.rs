//! id_vbdd: behaviour-driven tests as typed Voltaic values.
//!
//! The source is Voltaic on id_effect; `build.rs` compiles `src/*.vlt` into `OUT_DIR`, and
//! these `include!`s are the only Rust in the library.

pub mod model {
    include!(concat!(env!("OUT_DIR"), "/model.rs"));
}

pub mod tree {
    include!(concat!(env!("OUT_DIR"), "/tree.rs"));
}

pub mod change {
    include!(concat!(env!("OUT_DIR"), "/change.rs"));
}

pub mod driver {
    include!(concat!(env!("OUT_DIR"), "/driver.rs"));
}

pub mod protocol {
    include!(concat!(env!("OUT_DIR"), "/protocol.rs"));
}

pub mod suite {
    include!(concat!(env!("OUT_DIR"), "/suite.rs"));
}

pub mod runner {
    include!(concat!(env!("OUT_DIR"), "/runner.rs"));
}

pub mod demo {
    include!(concat!(env!("OUT_DIR"), "/demo.rs"));
}

pub mod coverage {
    include!(concat!(env!("OUT_DIR"), "/coverage.rs"));
}

pub mod report {
    include!(concat!(env!("OUT_DIR"), "/report.rs"));
}

pub mod cli {
    include!(concat!(env!("OUT_DIR"), "/cli.rs"));
}

pub mod live {
    include!(concat!(env!("OUT_DIR"), "/live.rs"));
}
