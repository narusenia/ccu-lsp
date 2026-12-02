// Wrong habit (C++/Java): function overloading by parameter type. Use distinct names or a macro.
// error: 'g' would shadow a previous declaration.
fn void g(int a) {}
fn void g(double a) {}
