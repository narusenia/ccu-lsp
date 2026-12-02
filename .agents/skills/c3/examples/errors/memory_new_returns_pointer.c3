// Wrong habit (Rust Box::new / value semantics): mem::new returns a pointer, Foo*, not a Foo.
// error: You cannot cast 'Foo*' to 'Foo'.
struct Foo { int x; }
fn void use() { Foo p = mem::new(Foo); }
