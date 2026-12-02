// Wrong habit: C++/Rust/Java generics List<int>. C3 uses List{int}.
// error: You need to add explicit parentheses to clarify precedence.
import std::collections::list;
fn void main() { List<int> l; }
