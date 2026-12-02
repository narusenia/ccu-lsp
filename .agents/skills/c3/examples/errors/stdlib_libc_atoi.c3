// Wrong habit: using C library functions (atoi, strlen, malloc) without import. Prefer String.to_int().
// error: Did you mean the function 'atoi' in module libc? If so please add 'import libc'.
fn void main() { int x = atoi("1"); }
