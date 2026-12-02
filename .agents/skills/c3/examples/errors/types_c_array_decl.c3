// Wrong habit (C): `int x[4];`. The size belongs to the type: `int[4] x;`.
// error: In C3, you need to use something like 'int[4] x' instead.
fn void f() { int x[4]; }
