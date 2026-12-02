// Wrong habit (Rust Result<T, E> / Zig E!T): there is no Result or error-union type. Write T? instead.
// error: A type name was expected here.
fn Result<int, fault> parse(int x) { return x; }
