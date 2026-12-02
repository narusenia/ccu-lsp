// Wrong habit: calling printf like C, without importing std::io and without the io:: prefix.
// error: Did you mean the function 'printf' in module std::io? If so please add 'import std::io'.
fn void main() { printf("x %d\n", 1); }
