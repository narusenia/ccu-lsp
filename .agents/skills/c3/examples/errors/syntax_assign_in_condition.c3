// Wrong habit (C): `if (x = f())`. Wrap in extra ( ) or compare with ==.
// error: An assignment in a conditional must have an extra parenthesis
fn void f(int x) { if (x = 1) {} }
