// Wrong habit (C++/Rust derive): comparing structs with ==. Compare fields (or overload ==).
// error: 'Point' does not support comparisons.
struct Point { int x; }
fn bool f(Point a, Point b) => a == b;
