use std::{env, process};

fn main() {
    let status = process::Command::new(env!("NDK_CLANG"))
        .arg(concat!("--target=", env!("NDK_TARGET")))
        .args(env::args_os().skip(1))
        .status()
        .expect("could not start NDK clang");
    process::exit(status.code().unwrap_or(1));
}
