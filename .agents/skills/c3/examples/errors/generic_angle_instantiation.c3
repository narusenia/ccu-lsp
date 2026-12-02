// Wrong habit (C++/Rust/Java): instantiate with <>. C3 declares params with <> but instantiates with {}.
// Correct: List{int} l;
// error: You need to add explicit parentheses to clarify precedence.
import std::collections::list;
fn void main() { List<int> l; }
