module ccu::features::signature_help_test;
import std::collections::object, std::encoding::json;
import ccu::lsp, ccu::index, ccu::features;

const String LIB = `module app::util;
<*
 Adds.
 @param a : "the first"
 @param b : "the second"
*>
fn int add(int a, int b) => a + b;
fn void log(String format, args...) {}
struct Point { int x; }
fn int Point.dist(&self, Point other) => 0;
`;

const String URI = "file:///w/main.c3";
const String MAIN = "module app;\nimport app::util;\nfn void run()\n{\n\tPoint p;\n\t%s\n}\n";

<*
 The SignatureHelp at the `|` in `stmt`, placed in the body of MAIN.
*>
fn Object* help(String stmt) @private
{
	String text = string::tformat(MAIN, stmt);
	sz at = text.index_of("|")!!;
	String src = text[:at].tconcat(text[at + 1..]);
	index::open_document(URI, 1, src);
	sz line;
	sz line_start;
	foreach (i, c : src[:at])
	{
		if (c != '\n') continue;
		line++;
		line_start = i + 1;
	}
	Object* params = json::tparse(string::tformat(`{"textDocument":{"uri":"%s"},"position":{"line":%d,"character":%d}}`,
		URI, line, at - line_start))!!;
	return features::signature_help(params);
}

fn String label(Object* r) @private => r.get("signatures")!!.get_at(0).get_string("label")!!;

fn long active(Object* r) @private => r.get_long("activeParameter")!!;

fn void signature_help() @test
{
	index::init_documents();
	defer index::free_documents();
	lsp::position_utf16 = true;
	index::open_document("file:///w/util.c3", 1, LIB);
	@pool()
	{
		Object* r = help("add(1, |");
		test::eq(label(r), "fn int add(int a, int b)");
		test::eq(r.get("signatures")!!.get_at(0).get_string("documentation")!!, "Adds.");
		Object* ps = r.get("signatures")!!.get_at(0).get("parameters")!!;
		test::eq(ps.get_len(), 2);
		test::eq(ps.get_at(1).get_string("label")!!, "int b");
		test::eq(active(r), 1);
		test::eq(ps.get_at(1).get_string("documentation")!!, "the second");
		// Named arguments pick their parameter.
		test::eq(active(help("add(b: 1, |")), 1);
		test::eq(active(help("add(b: |")), 1);
		test::eq(active(help("add(1, a: 2 + |")), 0);
		test::eq(active(help("add(p.x > 0 ? 1 : |")), 0);
		test::eq(active(help("add(|")), 0);
		test::eq(active(help("util::add(|1, 2);")), 0);
		// Nested calls and brackets inside arguments.
		test::eq(active(help("add(add(1, 2), |")), 1);
		test::eq(active(help("add(add(1, |")), 1);
		test::eq(active(help("add((1 + 2) * (int)p.x, |")), 1);
		// A method called on a value skips `self`; called on the type it does not.
		test::eq(active(help("p.dist(|")), 1);
		test::eq(label(help("p.dist(|")), "fn int Point.dist(&self, Point other)");
		test::eq(active(help("Point.dist(&p, |")), 1);
		// Variadic arguments stay on the last parameter.
		test::eq(active(help("log(\"a\", 1, 2, |")), 1);
		// Outside a call.
		test::eq(help("int x = (1 + |"), null);
		test::eq(help("add(1, 2);\n\t|"), null);
		test::eq(help("int[2] a = { add(1, 2), | };"), null);
		test::eq(help("unknown(|"), null);
		test::eq(features::signature_help(null), null);
	};
}
