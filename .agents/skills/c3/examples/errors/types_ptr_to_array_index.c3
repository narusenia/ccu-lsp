// Wrong habit (C): indexing an `int[3]*` like an int*. Use (*p)[i] or p.[i].
// error: You cannot cast 'int[3]' to 'int'.
fn void f() { int[3] a; int[3]* p = &a; int x = p[1]; }
