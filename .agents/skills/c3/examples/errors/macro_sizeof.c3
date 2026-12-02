// Wrong habit (C): sizeof(x). Use Type::size, $reflect(x).size or @sizeof(x).
// error: 'sizeof' could not be found
fn void main() { int x; sz s = sizeof(x); }
