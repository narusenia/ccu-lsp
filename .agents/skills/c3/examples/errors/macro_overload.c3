// Wrong habit (C++ overloading / C variadic tricks): two macros with one name.
// Correct: one macro with defaults (`b = 0`), optional `b = ...`, or raw vaargs `...`.
// error: 'foo' would shadow a previous declaration.
macro foo(x) { return x; }
macro foo(x, y) { return x + y; }
