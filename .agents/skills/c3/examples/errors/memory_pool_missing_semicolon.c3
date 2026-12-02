// Wrong habit (C block): forgetting the ';' after a trailing-body macro call. @pool() { ... }; needs it.
// error: Expected ';'
fn void use() { @pool() { int* p = mem::tnew(int); } }
