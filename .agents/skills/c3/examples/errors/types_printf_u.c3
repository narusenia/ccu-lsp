// Wrong habit (C): %u / %lu / %lld in io::printf. Use %d for every integer type.
// error: Format strings do not support '%u'.
import std::io;
fn void f() { uint x = 5; io::printfn("%u", x); }
