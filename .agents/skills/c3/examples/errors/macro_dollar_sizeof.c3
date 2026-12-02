// Wrong habit (C3 <= 0.7): $sizeof/$alignof/$nameof... removed in 0.8.0.
// Correct: $reflect(x).size or @sizeof(x)
// error: '$sizeof' could not be found
fn void main() { int x; sz s = $sizeof(x); }
