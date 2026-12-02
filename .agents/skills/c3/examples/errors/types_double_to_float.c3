// Wrong habit (C): `float f = some_double;`. Narrowing floats needs (float).
// error: 'double' cannot implicitly be narrowed to 'float', but you may use a cast.
fn void f(double d) { float x = d; }
