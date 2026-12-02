// Wrong habit (Go/Rust derive(PartialEq)): compare structs with == without an overload.
// Correct: fn bool Vec.eq(self, Vec o) @operator(==) => ...;
// error: 'Vec' does not support comparisons.
struct Vec { int x; }
fn void main() { Vec a; Vec b; bool c = a == b; }
