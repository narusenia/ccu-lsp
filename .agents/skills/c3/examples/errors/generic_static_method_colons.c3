// Wrong habit (C++/Rust): Type::method(&x). `::` on a type means a type PROPERTY in C3.
// Correct: Counter.inc(&c);  or c.inc();
// error: 'inc' is not a valid property for 'Counter'.
struct Counter { int n; }
fn void Counter.inc(&self) { self.n++; }
fn void main() { Counter c; Counter::inc(&c); }
