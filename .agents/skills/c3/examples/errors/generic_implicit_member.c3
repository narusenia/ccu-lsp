// Wrong habit (C++/Java): access fields without the receiver.
// Correct: self.n++;
// error: 'n' could not be found
struct Counter { int n; }
fn void Counter.inc(&self) { n++; }
