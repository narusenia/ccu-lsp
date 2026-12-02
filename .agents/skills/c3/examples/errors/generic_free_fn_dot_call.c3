// Wrong habit (D/Nim UFCS): call a free function with dot syntax. Only Type.name methods are dot-callable.
// Correct: fn void Counter.inc(&self) ... or call inc(&c)
// error: There is no field or method 'Counter.inc'.
struct Counter { int n; }
fn void inc(Counter* self) { self.n++; }
fn void main() { Counter c; c.inc(); }
