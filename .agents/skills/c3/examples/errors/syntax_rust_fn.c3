// Wrong habit (Rust/Go/Zig): `fn name(a: int) -> int`. C3: `fn int name(int a)`.
// error: A type name was expected, but this looks a variable or function name
fn add(a: int) -> int { return a; }
