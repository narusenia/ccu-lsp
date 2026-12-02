// Wrong habit (C): `e + 1` on an enum. Use e++ or (Color)(e.ordinal + 1).
// error: Cannot do the addition 'Color' + 'int'.
enum Color { RED, GREEN }
fn void f() { Color e = RED; Color x = e + 1; }
