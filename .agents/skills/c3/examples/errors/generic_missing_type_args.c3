// Wrong habit (Java raw types / Zig anytype): use a generic struct bare.
// Correct: Box{int} b;
// error: 'Box' is a generic struct, did you forget the parameters '{ ... }'?
struct Box <Type> { Type v; }
fn void main() { Box b; }
