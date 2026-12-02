// Wrong habit: `&7`. Address of a temporary uses `&&`.
// error: To take the address of a temporary value, use '&&' instead of '&'.
fn void g(int* p) {}
fn void f() { g(&7); }
