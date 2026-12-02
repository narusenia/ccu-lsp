// Wrong habit (C): arrays decaying to pointers. Take the address: `int* p = &a;`.
// error: You cannot cast 'int[3]' to 'int*'.
fn void f() { int[3] a; int* p = a; }
