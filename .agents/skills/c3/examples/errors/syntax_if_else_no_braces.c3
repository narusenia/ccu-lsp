// Wrong habit (C): `if (c) a(); else b();`. With an else, the then-part needs { } too.
// error: if-statements with an 'else' must use '{ }' even around a single statement.
fn void f(int x) {
	if (x == 0) x++;
	else { x--; }
}
