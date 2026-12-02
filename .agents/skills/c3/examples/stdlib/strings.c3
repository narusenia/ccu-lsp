// expect: parts=4 [a, b, , c]
// expect: skip=[a, b, c]
// expect: true true true
// expect: n=123 bad=string::MALFORMED_INTEGER fallback=-1
// expect: dir/3 temp! foobar trimmed
// expect: ds=x=5!
import std::io;

fn void main()
{
	String s = "a,b,,c";
	String[] parts = s.tsplit(",");                     // temp allocator, no free
	io::printfn("parts=%d %s", parts.len, parts);       // .len is a field, not len()
	String[] p2 = s.split(mem, ",", skip_empty: true);  // heap: free the array
	defer free(p2);                                     // parts are views into s
	io::printfn("skip=%s", p2);
	io::printfn("%s %s %s", s.contains("b,"), s.starts_with("a"), s.ends_with("c"));

	int n = "123".to_int()!!;                           // to_int returns int?
	int? bad = "12x".to_int();
	int fallback = "zz".to_int() ?? -1;
	if (catch err = bad) io::printfn("n=%d bad=%s fallback=%d", n, err, fallback);

	String f = string::format(mem, "%s/%d", "dir", 3);  // heap: free with same allocator
	defer f.free(mem);
	String t = string::tformat("%s!", "temp");          // temp: no free
	String c = "foo".concat(mem, "bar");
	defer c.free(mem);
	io::printfn("%s %s %s %s", f, t, c, "  trimmed \n".trim());

	DString ds;                                         // growable string builder
	ds.init(mem);
	defer ds.free();
	ds.append("x=");
	ds.appendf("%d", 5);
	ds.append_char('!');
	io::printfn("ds=%s", ds.str_view());

	ZString z = "hello".zstr_tcopy();                   // NUL-terminated copy for C
	String back = z.str_view();
	assert(back.len == 5 && z.len() == 5);
}
