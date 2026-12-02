// Wrong habit (C++/Rust): write nested instances inline, e.g. Vec<Vec<i32>>.
// Correct: alias IntList = List{int}; alias Grid = List{IntList}; Grid g;
// error: Recursively generic type declarations are only allowed inside of macros.
import std::collections::list;
fn void main() { List{List{int}} grid; }
