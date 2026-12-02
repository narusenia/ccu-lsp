// Wrong habit (C): `return 0;` from `fn void main()`. Use `fn int main()` to return a code.
// error: 'int' cannot implicitly be converted to 'void'
fn void main() { return 0; }
