// Wrong habit (C++/Java): overload methods by parameter list. No overloading in C3.
// Correct: one method with a default argument: fn void Counter.inc(&self, int by = 1)
// error: This method is already defined for 'Counter'.
struct Counter { int n; }
fn void Counter.inc(&self) { self.n++; }
fn void Counter.inc(&self, int by) { self.n += by; }
