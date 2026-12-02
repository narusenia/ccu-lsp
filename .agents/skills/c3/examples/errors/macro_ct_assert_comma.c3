// Wrong habit (C static_assert / runtime assert): $assert(cond, "msg").
// Correct: $assert cond : "msg";
// error: Expected ')'.
fn void main() { $assert(1 == 1, "msg"); }
