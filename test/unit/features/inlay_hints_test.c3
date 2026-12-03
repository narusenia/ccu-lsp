module ccu::features::inlay_hints_test;
import std::collections::object, std::encoding::json;
import ccu::lsp, ccu::index, ccu::features;

const String LIB = `module app::util;
fn int add(int a, int b) => a + b;
fn void log(String format, args...) {}
struct Point { int x; }
fn Point make(int x) => { x };
fn int Point.scale(&self, int factor) => self.x * factor;
module app::box <Type>;
struct Box { Type value; }
fn Type[] Box.all(&self) => {};
`;

const String MAIN = `module app;
import app::util, app::box;
fn void run(int a)
{
	var p = make(1);
	add(a, 2);
	p.scale(3);
	Point.scale(&p, 4);
	add(b: 1, a: 2);
	log("x", 1, 2);
	Box{Point} bx;
	foreach (i, q : bx.all()) {}
	var n = 5;
}
`;

<*
 The hints of MAIN in lines [first, last) as "line:col label" separated by " | ".
*>
fn String hints(long first = 0, long last = 100) @private
{
	Object* r = features::inlay_hint(json::tparse(string::tformat(
		`{"textDocument":{"uri":"file:///w/main.c3"},"range":{"start":{"line":%d,"character":0},"end":{"line":%d,"character":0}}}`,
		first, last))!!);
	DString out;
	out.tinit();
	for (sz i = 0; i < r.get_len(); i++)
	{
		Object* h = r.get_at(i);
		Object* pos = h.get("position")!!;
		if (i) out.append(" | ");
		out.appendf("%d:%d %s", pos.get_long("line")!!, pos.get_long("character")!!, h.get_string("label")!!);
	}
	return out.str_view();
}

fn void inlay_hints() @test
{
	index::init_documents();
	defer index::free_documents();
	lsp::position_utf16 = true;
	index::open_document("file:///w/util.c3", 1, LIB);
	index::open_document("file:///w/main.c3", 1, MAIN);
	@pool()
	{
		test::eq(hints(), "4:6 : Point | 4:14 x: | 5:8 b: | 6:9 factor: | 7:13 self: | 7:17 factor: | 9:5 format: | 11:14 : Point");
		test::eq(hints(5, 6), "5:8 b:");
		test::eq(features::inlay_hint(null), null);
	};
}
