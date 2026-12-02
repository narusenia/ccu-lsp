// Wrong habit (C): `bool b = 1;`. Use true/false, `x != 0`, or (bool).
// error: 'int' cannot implicitly be converted to 'bool', but you may use a cast.
fn void f() { bool b = 1; }
