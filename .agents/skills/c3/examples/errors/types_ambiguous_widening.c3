// Wrong habit (C): `long x = a + b;` with int operands. Cast an operand: `(long)a + b`.
// error: because the widening of the expression may be done in more than one way.
fn void f(int a, int b) { long g = a + b; }
