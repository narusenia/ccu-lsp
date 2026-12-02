// Wrong habit (Rust/Zig): `1i32` / `1u8` literal suffixes. Use u, l, ul, ll, ull, f or a cast.
// error: This doesn't seem to be a valid literal.
fn void f() { int x = 1i32; }
