// Wrong habit: name a value parameter like a type. Value params must be UPPER_CASE.
// Correct: struct Buf <Type, LEN> { Type[LEN] data; }
// error: Expected a type, not a value, for parameter 'Len'.
struct Buf <Type, Len> { Type[Len] data; }
fn void main() { Buf{int, 4} b; }
