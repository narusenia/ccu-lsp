// Wrong habit (Go interface{}, Rust Box<dyn Any>): store a value in `any`. any wraps a POINTER.
// Correct: any a = &i;
// error: You cannot cast 'int' to 'any'.
fn void main() { int i; any a = i; }
