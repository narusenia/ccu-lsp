// Wrong habit (C): relying on C precedence for mixed bitwise ops / chained comparisons.
// error: You need to add explicit parentheses to clarify precedence.
fn bool f(int a, int b, int c) => a < b == c < a;
