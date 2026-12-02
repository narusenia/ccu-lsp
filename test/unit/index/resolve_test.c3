module ccu::index::resolve_test;
import std::io, std::os::env, std::collections::list, std::time, ccu::index, ccu::project;

const String UTIL = `module app::util;
<*
 Adds.
 @param a : "first"
 @require a > 0
 @return "the sum"
*>
fn int add(int a, int b) => a + b;
struct Point { int x; int y; }
fn int Point.len(&self) => self.x;
module other;
fn void hidden() {}
module std::core::extra;
macro @always() {}
`;

const String MAIN = `module app;
import app::util;
const int LIMIT = 3;
fn int run(int n)
{
	int total = n;
	for (int i = 0; i < LIMIT; i++)
	{
		total += util::add(i, 1) + add(i, 2);
	}
	Point p;
	p.len();
	Point.len(&p);
	hidden();
	@always();
	return total + p.x + i + later_local;
}
fn void later() { int later_local; }
`;

<*
 The declarations at the first occurrence of `needle` in MAIN, `delta` bytes into it.
*>
fn List{index::Resolved} at(String needle, sz delta = 0)
{
	index::Document* doc = index::get_document(MAIN_URI)!!;
	return index::resolve(MAIN_URI, doc.ast, doc.text.index_of(needle)!! + delta);
}

<*
 The single declaration found; its name, kind and the line of its name.
*>
fn void expect(List{index::Resolved} found, String name, String uri, sz line)
{
	test::eq(found.len(), 1);
	index::Resolved r = found[0];
	test::eq(r.decl.name, name);
	test::eq(r.uri, uri);
	sz l = 1;
	foreach (c : r.ast.src[:r.decl.name_span.start]) if (c == '\n') l++;
	test::eq(l, line);
}

const String UTIL_URI = "file:///w/util.c3";
const String MAIN_URI = "file:///w/main%20file.c3";

fn void resolution_order() @test
{
	index::init_documents();
	defer index::free_documents();
	index::open_document(UTIL_URI, 1, UTIL);
	index::open_document(MAIN_URI, 1, MAIN);
	@pool()
	{
		expect(at("= n;", 2), "n", MAIN_URI, 4);                // parameter
		expect(at("i < LIMIT"), "i", MAIN_URI, 7);              // for variable
		expect(at("total +=", 0), "total", MAIN_URI, 6);        // local of the outer scope
		expect(at("LIMIT;", 0), "LIMIT", MAIN_URI, 3);          // same module
		expect(at("util::add", 7), "add", UTIL_URI, 8);         // qualified by suffix
		expect(at("add(i, 2)"), "add", UTIL_URI, 8);            // imported
		expect(at("Point p"), "Point", UTIL_URI, 9);            // imported type
		expect(at("p.len", 2), "len", UTIL_URI, 10);            // method through a typed local
		expect(at("Point.len", 6), "len", UTIL_URI, 10);        // method through the type
		expect(at("p.x", 2), "x", UTIL_URI, 9);                 // member
		expect(at("@always"), "@always", UTIL_URI, 14);         // std::core is always visible
		test::eq(at("hidden").len(), 0);                        // not imported
		test::eq(at("i + later", 0).len(), 0);                  // the for variable is out of scope
		test::eq(at("later_local").len(), 0);                   // a local of another function
		test::eq(at("util::", 0).len(), 0);                     // module path segment
	};
}

fn void self_and_its_members() @test
{
	index::init_documents();
	defer index::free_documents();
	index::open_document(UTIL_URI, 1, UTIL);
	@pool()
	{
		index::Document* doc = index::get_document(UTIL_URI)!!;
		sz offset = doc.text.index_of("self.x")!!;
		List{index::Resolved} found = index::resolve(UTIL_URI, doc.ast, offset);
		test::eq(found.len(), 1);
		test::eq(found[0].decl.name, "self");
		expect(index::resolve(UTIL_URI, doc.ast, offset + 5), "x", UTIL_URI, 9);   // member through `self`
	};
}

fn void open_documents_override_disk_files() @test
{
	index::init_documents();
	defer index::free_documents();
	@pool()
	{
		Path dir = path::temp_directory(tmem)!!.tappend("ccu-index-override")!!;
		if (path::exists(dir)) path::rmtree(dir)!!;
		path::mkdir(dir)!!;
		defer (void)path::rmtree(dir);
		Path file = dir.tappend("a b.c3")!!;
		file::save(file, "module m;\nfn void on_disk() {}\n")!!;
		index::index_file(file)!!;
		test::eq(index::symbols_named("on_disk").len, 1);
		String uri = index::path_to_uri(tmem, file);
		index::open_document(uri, 1, "module m;\nfn void edited() {}\n");
		test::eq(index::symbols_named("on_disk").len, 0);
		test::eq(index::symbols_named("edited").len, 1);
		index::Document* doc = index::get_document(uri)!!;
		doc.edit(0, doc.text.len, "module m;\nfn void again() {}\n");
		doc.reparse();
		test::eq(index::symbols_named("edited").len, 0);
		test::eq(index::symbols_named("again").len, 1);
		index::close_document(uri);
		test::eq(index::symbols_named("again").len, 0);
		test::eq(index::symbols_named("on_disk").len, 1);
		test::eq(index::symbols_named("on_disk")[0].source.uri, uri);
	};
}

<*
 Indexes the standard library in CCU_STDLIB (set by `mise run test`) and resolves `io::printn`.
*>
fn void resolves_into_the_stdlib() @test
{
	index::init_documents();
	defer index::free_documents();
	@pool()
	{
		String? root = env::tget_var("CCU_STDLIB");
		if (catch root)
		{
			io::eprintn("CCU_STDLIB is not set: skipping the stdlib index test");
			return;
		}
		Clock clock = clock::now();
		List{String} files;
		files.tinit();
		project::add_dir(tmem, root, true, &files);
		foreach (f : files) index::index_file(f)!!;
		io::printfn("indexed %d stdlib files in %d ms", files.len(), clock.mark().to_ms());
		String src = "module t;\nimport std::io;\nfn void main() { io::printn(\"x\"); String s; s.trim(); }\n";
		index::open_document("file:///t.c3", 1, src);
		index::Document* doc = index::get_document("file:///t.c3")!!;
		List{index::Resolved} found = index::resolve("file:///t.c3", doc.ast, src.index_of("printn")!!);
		test::@check(found.len() >= 1);
		test::eq(found[0].decl.name, "printn");
		test::@check(found[0].uri.ends_with("/io/io.c3"));
		found = index::resolve("file:///t.c3", doc.ast, src.index_of("trim")!!);
		test::@check(found.len() >= 1);
		test::eq(found[0].decl.parent.name, "String");
	};
}
