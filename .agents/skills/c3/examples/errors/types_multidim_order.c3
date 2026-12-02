// Wrong habit (C): `int[2][3]` read as 2 rows of 3. In C3 it is 3 elements of int[2].
// error: An index of '2' is out of range, a value between 0 and 1 was expected.
fn void f() { int[2][3] m; m[1][2] = 3; }
