// Wrong habit: positional argument after a named one.
// error: Named arguments must be placed after positional arguments.
fn void g(int a, int b) {}
fn void f() { g(a: 1, 2); }
