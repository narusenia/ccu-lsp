// Wrong habit (C): mixing int and uint of the same width. Signed <-> unsigned needs a cast.
// error: 'int' cannot implicitly be narrowed to 'uint', but you may use a cast.
fn void f(int a) { uint u = a; }
