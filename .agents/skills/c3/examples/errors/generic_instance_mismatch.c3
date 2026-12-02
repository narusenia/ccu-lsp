// Wrong habit (Java erasure / C void*): treat different instances as compatible.
// error: It is not possible to cast 'Foo{int}' to 'Foo{double}'.
struct Foo <Type> { Type a; }
fn void main() { Foo{int} g = { 1 }; Foo{double} h = g; }
