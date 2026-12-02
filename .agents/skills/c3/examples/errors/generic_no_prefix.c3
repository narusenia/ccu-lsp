// Wrong habit (C++ using / Rust use): call an imported generic function without its module.
// Correct: stack::first_of{int}(...)
// error: Functions from other modules must be prefixed with the module name
module app;
import stack;
fn void main() { int x = first_of{int}(null); }

module stack <Type>;
struct Stack { Type a; }
fn Type first_of(Stack* s) => s.a;
