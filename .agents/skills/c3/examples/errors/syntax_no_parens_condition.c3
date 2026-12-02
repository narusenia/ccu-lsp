// Wrong habit (Go/Rust/Zig): `if x > 0 { }`. Conditions need ( ).
// error: Expected '('.
fn void f(int x) { if x > 0 { x--; } }
