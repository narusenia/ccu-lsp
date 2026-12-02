// String (char[] slice), ZString (char* NUL-terminated), char arrays, raw strings.
// expect: str 5 el true
// expect: zed
// expect: raw 4
// expect: view 3
// expect: buf Bbc
import std::io;

extern fn int puts(ZString s);    // C APIs take ZString / char*

fn void main()
{
	String s = "hello";           // String = typedef inline char[]: has .len, slicing, ==
	io::printfn("str %d %s %s", s.len, s[1..2], s == "hello");
	ZString z = "zed";            // literals convert to ZString directly
	puts(z);
	String raw = `a\nb`;          // backtick raw string: no escapes
	io::printfn("raw %d", raw.len);
	String view = z.str_view();   // ZString -> String: .str_view()
	io::printfn("view %d", view.len);
	ZString back = (ZString)"lit";  // String -> ZString: explicit cast (must be NUL-terminated)
	char* cp = s;                 // String -> char*: implicit
	char[4] buf = "abc";          // array gets a mutable copy; literals themselves are read-only
	buf[0] = 'B';
	io::printfn("buf %s", (String)buf[:3]);
}
