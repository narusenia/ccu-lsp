// Wrong habit: io::readline() with no allocator. Use io::readline(mem) (free it) or io::treadline().
// error: 'readline' expects 1-3 parameters, but none were provided.
import std::io;
fn void main() { String s = io::readline()!!; }
