// Wrong habit (C3 <= 0.7): Foo.typeid. Use Foo::typeid.
// error: A type can't appear here.
struct Foo { int a; }
fn void main() { typeid t = Foo.typeid; }
