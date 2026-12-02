// Wrong habit (C3 <= 0.7): .nameof. Use Type::name, $reflect(x).name; enums use .description.
// error: does not have a member or method 'nameof'.
fn void main() { String s = int.nameof; }
