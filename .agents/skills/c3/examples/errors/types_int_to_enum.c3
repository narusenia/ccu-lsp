// Wrong habit (C): assigning an int to an enum variable. Cast or use Color::from_ordinal(n).
// error: Implicitly casting 'int' to 'Color' is not permitted
enum Color { RED, GREEN }
fn void f() { Color e = 1; }
