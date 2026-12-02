// Wrong habit (C++/Java): overload free functions by parameter types. No overloading.
// Correct: distinct names (foo_int, foo_double) or a macro / generic function.
// error: 'foo' would shadow a previous declaration.
fn int foo(int x) => x;
fn int foo(double x) => (int)x;
