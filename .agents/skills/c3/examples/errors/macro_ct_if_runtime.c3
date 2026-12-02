// Wrong habit: $if on a runtime value. $if/$switch/$for take compile-time constants only.
// Correct: if (x > 2) x++;
// error: Compile time evaluation requires a compile time constant value.
fn void main() { int x = 3; $if x > 2: x++; $endif }
