// Wrong habit (C/Zig inline for): braces or parens for compile-time loops.
// Correct: $for var $i = 0; $i < 3; $i++: ... $endfor
// error: Expected ':'.
fn void main() { $for var $i = 0; $i < 3; $i++ { } }
