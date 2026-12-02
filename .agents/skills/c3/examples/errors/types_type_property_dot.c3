// Wrong habit: `int.max` / `int.sizeof`. Type properties use `::`: int::max, int::size.
// error: 'int' does not have a member or method 'max'.
fn void f() { int m = int.max; }
