// Wrong habit (C #if around declarations): $if at the top level.
// Correct: fn void foo() @feat(POSIX) {}   (or @if(...) inside generics)
// error: Expected the start of a global declaration here.
$if true:
fn void foo() {}
$endif
