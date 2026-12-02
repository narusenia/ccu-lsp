// Wrong habit (Zig `unreachable` keyword / Rust unreachable!()): in C3 it is a macro call: unreachable() or unreachable("msg").
// error: Expected a macro followed by (...).
fn int f(bool b) { if (b) return 1; unreachable; }
