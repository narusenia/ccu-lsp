// Wrong habit (C): `enum { A = 1, B }`. enum values are 0..n-1; use `constset` for explicit values.
// error: Expected '}'.
enum Color { RED = 1, GREEN }
