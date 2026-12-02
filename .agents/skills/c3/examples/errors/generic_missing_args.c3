// Wrong habit (C++/Rust): expect argument-based inference. C3 never infers from call arguments.
// Correct: square{int}(3)  (inference only from the assigned-to generic type)
// error: 'square' is a generic function, did you forget the parameters '{ ... }'?
fn Type square(Type t) <Type> => t * t;
fn void main() { int x = square(3); }
