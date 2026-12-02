// Wrong habit (Go interface{} / Rust Box<dyn Any>): passing a value as `any`. Pass a pointer.
// error: You cannot cast 'int' to 'any'.
fn void g(any a) {}
fn void f() { g(3); }
