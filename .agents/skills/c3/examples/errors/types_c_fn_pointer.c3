// Wrong habit (C): `int (*cb)(int)`. Declare `alias Cb = fn int(int);` and use Cb.
// error: Expected a parameter.
fn void f(int (*cb)(int)) {}
