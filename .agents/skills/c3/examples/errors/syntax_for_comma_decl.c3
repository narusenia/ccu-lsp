// Wrong habit (C): `for (int i = 0, j = 0; ...)`. Repeat the type: `int i = 0, int j = 0`.
// error: 'j' could not be found
fn void f() { for (int i = 0, j = 0; i < 3; i++) {} }
