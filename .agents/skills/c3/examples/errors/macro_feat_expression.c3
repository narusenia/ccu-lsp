// @feat takes feature names combined with | & ! (and commas), not && / || or arbitrary expressions.
// Correct: @feat(POSIX & MACOS)
// error: Arbitrary expressions are only valid when using `@if`.
fn void foo() @feat(POSIX && MACOS) {}
