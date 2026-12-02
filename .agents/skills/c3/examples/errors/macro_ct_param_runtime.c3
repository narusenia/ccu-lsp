// Wrong habit (Zig comptime inference / C++ constexpr): pass a runtime value to a $param.
// Correct: dbl(3) with a literal/const, or use a normal parameter `n`.
// error: A compile time parameter must always be a compile-time constant value
macro int dbl(int $n) => $n * 2;
fn void main() { int n = 3; int x = dbl(n); }
