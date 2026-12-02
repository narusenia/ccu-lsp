// Wrong habit: allocating stdlib calls without an allocator. split/format/copy/concat take one first (mem, tmem) or use the t-prefixed variant (tsplit, tformat).
// error: You cannot cast 'String' to 'Allocator'.
import std::io;
fn void main() { String[] p = "a,b".split(","); }
