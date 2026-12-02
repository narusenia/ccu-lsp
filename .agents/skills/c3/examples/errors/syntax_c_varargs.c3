// Wrong habit (C): `fn void log(...)`. Use typed `int... xs` or `args...` (any[]).
// error: C-style variadic arguments '...' are not supported for regular functions
fn void log(...) {}
