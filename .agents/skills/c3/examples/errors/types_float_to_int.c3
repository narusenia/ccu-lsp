// Wrong habit (C): `int x = some_double;`. float -> int always needs (int).
// error: 'double' cannot implicitly be converted to 'int', but you may use a cast.
fn void f(double d) { int x = d; }
