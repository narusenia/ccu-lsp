module ccu::features::references_test;
import std::collections::object, std::encoding::json;
import ccu::lsp, ccu::index, ccu::features;

const String LIB = `module app::util;
fn int add(int a, int b) => a + b;
struct Point { int x; }
fn int Point.len(&self) => self.x;
fn int twice(int a) => add(a, a);
`;

const String MAIN = `module app;
import app::util;
fn int run(Point p)
{
	int total = add(p.x, 1);
	total += p.len() + util::add(total, p.x);
	return total;
}
fn void other() { int total; total++; }
`;

const String LIB_URI = "file:///w/util.c3";
const String MAIN_URI = "file:///w/main.c3";

<*
 The references to the name at the first occurrence of `needle` in `src` (opened as `uri`):
 "uri-file:line:column" entries joined by spaces.
*>
fn String refs(String uri, String src, String needle, bool include_decl = false) @private
{
	sz at = src.index_of(needle)!!;
	sz line;
	sz line_start;
	foreach (i, c : src[:at])
	{
		if (c != '\n') continue;
		line++;
		line_start = i + 1;
	}
	Object* params = json::tparse(string::tformat(
		`{"textDocument":{"uri":"%s"},"position":{"line":%d,"character":%d},"context":{"includeDeclaration":%s}}`,
		uri, line, at - line_start, include_decl))!!;
	Object* r = features::references(params);
	if (!r) return "null";
	DString out;
	out.tinit();
	for (sz i = 0; i < r.get_len(); i++)
	{
		Object* loc = r.get_at(i);
		Object* start = loc.get("range")!!.get("start")!!;
		String file = loc.get_string("uri")!!;
		if (i) out.append(" ");
		out.appendf("%s:%d:%d", file[file.rindex_of_char('/')!! + 1..], start.get_long("line")!!, start.get_long("character")!!);
	}
	return out.str_view();
}

fn void references() @test
{
	index::init_documents();
	defer index::free_documents();
	lsp::position_utf16 = true;
	index::open_document(LIB_URI, 1, LIB);
	index::open_document(MAIN_URI, 1, MAIN);
	@pool()
	{
		// A function, from a use and from its declaration, across files.
		test::eq(refs(MAIN_URI, MAIN, "add("), "util.c3:4:23 main.c3:4:13 main.c3:5:26");
		test::eq(refs(LIB_URI, LIB, "add(", true), "util.c3:1:7 util.c3:4:23 main.c3:4:13 main.c3:5:26");
		// A field and a method through inferred receivers.
		test::eq(refs(MAIN_URI, MAIN, "x,", true), "util.c3:2:19 util.c3:3:32 main.c3:4:19 main.c3:5:39");
		test::eq(refs(MAIN_URI, MAIN, "len"), "main.c3:5:12");
		// A local: only its own function, not the same name elsewhere.
		test::eq(refs(MAIN_URI, MAIN, "total", true), "main.c3:4:5 main.c3:5:1 main.c3:5:30 main.c3:6:8");
		test::eq(refs(MAIN_URI, MAIN, "total++"), "main.c3:8:29");
		test::eq(refs(MAIN_URI, MAIN, "{"), "null");
	};
}
