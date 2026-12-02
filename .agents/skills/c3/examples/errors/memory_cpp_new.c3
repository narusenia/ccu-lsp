// Wrong habit (C++/Java): new Foo(). C3 uses library macros: mem::new(Foo) (heap) or mem::tnew(Foo) (temp).
// error: Expected ';'
struct Foo { int x; }
fn void use() { Foo* p = new Foo(); }
