// Wrong habit (C): `int a, b = 4;`. Declare one initialized variable per statement.
// error: Multiple variable declarations cannot use initialization.
fn void f() { int a, b = 4; }
