// Wrong habit (Rust trait &self): interface methods omit the receiver entirely.
// Correct: interface Shape { fn double area(); }
// error: Only typed parameters are allowed for functions.
interface Shape { fn double area(&self); }
