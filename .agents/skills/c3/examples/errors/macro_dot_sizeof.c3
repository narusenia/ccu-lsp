// Wrong habit (C3 <= 0.7): Type.sizeof. Type properties use :: since 0.8.0.
// Correct: int::size
// error: 'int' does not have a member or method 'sizeof'.
fn void main() { sz s = int.sizeof; }
