// Wrong habit (C): sizeof(T). C3 uses the type property Foo::size (and $sizeof is gone in 0.8).
// error: 'sizeof' could not be found
struct Foo { int x; }
fn void use() { void* p = malloc(sizeof(Foo)); free(p); }
