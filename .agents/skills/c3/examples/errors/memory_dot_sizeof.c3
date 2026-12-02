// Wrong habit (C3 <= 0.7 / D): Foo.sizeof. In 0.8 type properties use `::`: Foo::size.
// error: No method or inner struct/union 'Foo.sizeof' found.
struct Foo { int x; }
fn void use() { void* p = malloc(Foo.sizeof); free(p); }
