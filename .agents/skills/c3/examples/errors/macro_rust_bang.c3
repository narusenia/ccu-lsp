// Wrong habit (Rust): name!(...) macro calls. C3 macros are called like functions (@name for @-macros).
// Correct: io::printn("x");
// error: Expected a macro followed by (...).
import std::io;
fn void main() { io::printn!("x"); }
