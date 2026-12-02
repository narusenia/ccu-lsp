// Wrong habit (Rust Err(e) / Zig return error.X): returning the fault value itself. Add a trailing `~`: return NEG~;
// error: You need to add a trailing '~' here to make this an optional.
excuse NEG;
fn int? parse(int x) { if (x < 0) return NEG; return x; }
