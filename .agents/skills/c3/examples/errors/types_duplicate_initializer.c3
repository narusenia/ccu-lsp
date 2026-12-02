// Wrong habit: assigning a member twice in one initializer (last-wins in C).
// error: This element is assigned twice in the same initializer.
struct Point { int x; int y; }
fn void f() { Point p = { .x = 1, .x = 2 }; }
