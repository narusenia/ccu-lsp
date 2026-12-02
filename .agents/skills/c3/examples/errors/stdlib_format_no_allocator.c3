// Wrong habit: string::format("...") like a Go Sprintf. Pass an allocator, or use string::tformat.
// error: You cannot cast 'String' to 'Allocator'.
import std::io;
fn void main() { String s = string::format("%d", 1); }
