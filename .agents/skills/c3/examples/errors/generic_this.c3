// Wrong habit (C++/Java/JS): implicit `this`. The receiver is the named first parameter.
// Correct: fn void Counter.inc(&self) { self.n++; }
// error: 'this' could not be found
struct Counter { int n; }
fn void Counter.inc(&self) { this.n++; }
