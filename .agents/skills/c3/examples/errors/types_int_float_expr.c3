// Wrong habit (C): `double d = i + 2;`. Arithmetic results do not widen implicitly; cast an operand.
// error: This conversion requires an explicit cast to 'double'
fn void f(int i) { double d = i + 2; }
