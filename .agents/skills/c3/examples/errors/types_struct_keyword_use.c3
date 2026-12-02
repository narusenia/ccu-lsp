// Wrong habit (C): `struct Point p;`. Types are used by name only.
// error: Unexpected 'struct' found when expecting a statement.
struct Point { int x; }
fn void f() { struct Point p; }
