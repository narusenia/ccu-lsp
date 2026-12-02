// Wrong habit (C): `struct { ... } name;`. In C3 the member name follows `struct`: `struct name { ... }`.
// error: A type name was expected, but this looks a variable or function name
struct Shape { int a; struct { int x; } pos; }
