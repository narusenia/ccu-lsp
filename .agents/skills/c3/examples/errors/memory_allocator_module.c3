// Wrong habit (older docs/blog): allocator::new(a, T). In 0.8.6 the explicit-allocator macros live in alloc::, e.g. alloc::new(a, T).
// error: 'new' could not be found, try importing the 'allocator' module.
struct Foo { int x; }
fn void use() { Foo* p = allocator::new(mem, Foo); free(p); }
