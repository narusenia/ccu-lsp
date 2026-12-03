module ccu::index::check_test;
import std::io, std::os::env, std::collections::list, ccu::index, ccu::project;

const String CORE = "module std::core::fake;\nfn void* malloc(sz n) => null;\n";

const String LIB = `module app::util;
fn int add(int a, int b) => a + b;
struct Point { int x; }
fn int Point.len(&self) => self.x;
enum Color { RED }
struct Wrap { inline Point p; }
macro @each(int n; @body(int i)) { @body(n); }
`;

<*
 The own diagnostics of `body` placed in a function of module `app`, as "name:message" lines.
*>
fn String check(String body, String head = "import app::util;") @private
{
	String src = string::tformat("module app;\n%s\nfn void f(Point p, Color c, Wrap w, any a)\n{\n%s\n}\n", head, body);
	index::open_document("file:///w/main.c3", 1, src);
	index::Document* doc = index::get_document("file:///w/main.c3")!!;
	DString out;
	out.tinit();
	foreach (u : index::unresolved(doc.source.uri, doc.ast)) out.appendf("%s:%s\n", doc.ast.text(u.span), u.message);
	return out.str_view();
}

fn void reports_unknown_names_and_members() @test
{
	index::init_documents();
	defer index::free_documents();
	index::open_document("file:///w/core.c3", 1, CORE);
	index::open_document("file:///w/util.c3", 1, LIB);
	@pool()
	{
		test::eq(check("int total = 1;\ntotl++;"), "totl:'totl' could not be found, did you spell it right?\n");
		test::eq(check("util::ad(1, 2);"), "ad:'ad' could not be found, did you spell it right?\n");
		test::eq(check("p.y = 1;"), "y:There is no field or method 'Point.y'.\n");
		test::eq(check("Point* q = &p;\nq.y = 1;"), "y:There is no field or method 'Point.y'.\n");
		// Known names and members.
		test::eq(check("int total = add(p.x, p.len());\nfor (int i = 0; i < total; i++) {}\nmalloc(4);"), "");
		test::eq(check("if (try v = maybe()) v++;"), "maybe:'maybe' could not be found, did you spell it right?\n");
		test::eq(check("@each(3; int k) { k++; };"), "");
		test::eq(check("var g = fn int(int z) => z + 1;"), "");
		test::eq(check("add(a: 1, b: 2);\nPoint q = { .x = 1 };"), "");
		test::eq(check("bool b = $defined(nothing_here);"), "");
		// Uncertain: inline members, enums, any, unknown receivers.
		test::eq(check("w.x = 1;\nc.ordinal;\na.type;\nunknown_thing.z;"), "unknown_thing:'unknown_thing' could not be found, did you spell it right?\n");
		// Not checked: syntax errors, imports of modules that are not indexed.
		test::eq(check("totl++\nint"), "");
		test::eq(check("totl++;", "import app::util, nowhere;"), "");
	};
}


<*
 With the standard library in CCU_STDLIB (set by `mise run test`): no own diagnostics on any of
 its files (REQ-PROJ-005).
*>
fn void no_false_positives_on_the_stdlib() @test
{
	index::init_documents();
	defer index::free_documents();
	@pool()
	{
		String? root = env::tget_var("CCU_STDLIB");
		if (catch root)
		{
			io::eprintn("CCU_STDLIB is not set: skipping the stdlib diagnostics test");
			return;
		}
		List{String} files;
		files.tinit();
		project::add_dir(tmem, root, true, &files);
		foreach (f : files) index::index_file(f)!!;
		sz count;
		foreach (src : index::sources)
		{
			foreach (u : index::unresolved(src.uri, src.ast))
			{
				if (count++ < 40) io::eprintfn("%s:%s: %s", src.path, src.ast.text(u.span), u.message);
			}
		}
		test::eq(count, 0);
	};
}
