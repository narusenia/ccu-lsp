// Wrong habit (C++17/Go/Swift): `fallthrough`. C3 uses `nextcase;`.
// error: 'fallthrough' could not be found
fn void f(int x) { switch (x) { case 1: x++; fallthrough; case 2: x--; } }
