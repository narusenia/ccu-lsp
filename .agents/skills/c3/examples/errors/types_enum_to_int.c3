// Wrong habit (C): enum used as an int. Use .ordinal or (int)e.
// error: It is not possible to implicitly cast the enum 'Color' to 'int'
enum Color { RED, GREEN }
fn void f() { Color e = RED; int i = e; }
