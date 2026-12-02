// expect: c_abs=4
// Calling C: declare with `extern fn`, use C-compatible types (CInt, ZString, CLong...).
import std::io;

extern fn CInt abs(CInt x);               // from libc, linked by default
extern fn CInt puts(ZString s);

fn void main()
{
	io::printfn("c_abs=%d", abs(-4));
	puts("from C puts");                   // String literals convert to ZString
}
