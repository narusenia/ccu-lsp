// Wrong habit (Rust/Swift): impl/extension blocks. C3 has none.
// Correct: fn int Foo.get(&self) => self.a;
// error: A type name was expected, but this looks a variable or function name
struct Foo { int a; }
impl Foo { fn int get(&self) => self.a; }
