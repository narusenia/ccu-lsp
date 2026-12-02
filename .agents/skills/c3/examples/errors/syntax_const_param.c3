// Wrong habit (C/C++): `const char*` parameters. Use `@param [in]` contracts instead.
// error: 'const' is not allowed here
fn void f(const char* s) {}
