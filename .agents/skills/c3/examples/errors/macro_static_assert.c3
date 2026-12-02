// Wrong habit (C11/C++): static_assert. Use $assert.
// error: 'static_assert' could not be found
fn void main() { static_assert(1 == 1, "ok"); }
