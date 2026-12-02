module ccu::features::completion_test;
import std::io, std::os::env, std::collections::list, std::collections::object, std::encoding::json;
import ccu::lsp, ccu::index, ccu::features, ccu::project;

const String LIB = `module app::util;
<*
 Adds.
*>
fn int add(int a, int b) => a + b;
struct Point { int x; int y; union { int raw; float f; } }
enum Color { RED, GREEN }
fn int Point.len(&self) => self.x;
module app::util::deep;
fn void nested() {}
fn void secret() @private {}
fn void mine() @local {}
module other;
fn void hidden() {}
`;

const String URI = "file:///w/main.c3";

<*
 The CompletionList at the `|` in `text`, which is opened as URI without the `|`.
*>
fn Object* complete(String text) @private
{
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
	return features::completion(params);
}

fn Object* items(Object* list) @private => list.get("items")!!;

<*
 The item labelled `label`, or null.
*>
fn Object* item(Object* list, String label) @private
{
	Object* all = items(list);
	for (sz i = 0; i < all.get_len(); i++)
	{
		if (all.get_at(i).get_string("label")!! == label) return all.get_at(i);
	}
	return null;
}

fn long kind(Object* list, String label) @private => item(list, label).get_long("kind")!!;

fn String detail(Object* list, String label) @private => item(list, label).get_string("detail")!!;

fn void open_lib() @private
{
	index::init_documents();
	lsp::position_utf16 = true;
	index::open_document("file:///w/util.c3", 1, LIB);
}

const String MAIN = "module app;\nimport app::util;\nconst int LIMIT = 3;\nfn int run(int n)\n{\n\tint total = n;\n\t%s\n\treturn 0;\n}\n";

<*
 Completes MAIN with `stmt` as the statement after `int total = n;`.
*>
fn Object* in_body(String stmt) @private => complete(string::tformat(MAIN, stmt));

fn void unqualified_names() @test
{
	open_lib();
	defer index::free_documents();
	@pool()
	{
		Object* r = in_body("to|");
		test::eq(kind(r, "total"), 6);
		test::eq(detail(r, "total"), "int");
		test::eq(item(r, "n"), null);                       // filtered by the prefix
		test::eq(r.get_bool("isIncomplete")!!, false);

		r = in_body("|");
		test::eq(kind(r, "n"), 6);                          // parameter
		test::eq(kind(r, "LIMIT"), 21);                     // same module
		test::eq(detail(r, "LIMIT"), "int");
		test::eq(kind(r, "add"), 3);                        // imported
		test::eq(detail(r, "add"), "fn int add(int a, int b)");
		test::eq(item(r, "add").get_string("documentation")!!, "Adds.");
		test::eq(kind(r, "Point"), 22);
		test::eq(kind(r, "Color"), 13);
		test::eq(kind(r, "nested"), 3);                     // imports are recursive
		test::eq(kind(r, "while"), 14);                     // keyword
		test::eq(kind(r, "util"), 9);                       // module qualifier
		test::eq(detail(r, "util"), "app::util");
		test::eq(kind(r, "deep"), 9);
		test::eq(item(r, "hidden"), null);                  // not imported
		test::eq(item(r, "len"), null);                     // methods need a receiver
		test::eq(item(r, "x"), null);                       // members need a receiver

		r = in_body("$i|");
		test::eq(kind(r, "$if"), 14);
		test::eq(item(r, "if"), null);

		r = in_body("int add = 1; ad|");                   // a local shadows the import, once
		test::eq(items(r).get_len(), 1);
		test::eq(kind(r, "add"), 6);

		r = in_body("whi|");
		test::eq(kind(r, "while"), 14);
		r = in_body("while|");                             // a complete keyword is still a prefix
		test::eq(kind(r, "while"), 14);
	};
}

fn void qualified_names() @test
{
	open_lib();
	defer index::free_documents();
	@pool()
	{
		Object* r = in_body("util::|");                    // broken: nothing after `::`
		test::eq(kind(r, "add"), 3);
		test::eq(kind(r, "Point"), 22);
		test::eq(kind(r, "deep"), 9);                       // sub-module
		test::eq(detail(r, "deep"), "app::util::deep");
		test::eq(item(r, "len"), null);
		test::eq(item(r, "nested"), null);                  // in the sub-module, not in util
		test::eq(item(r, "while"), null);
		test::eq(item(r, "total"), null);

		r = in_body("util::ad|");
		test::eq(items(r).get_len(), 1);
		test::eq(kind(r, "add"), 3);

		r = in_body("app::util::deep::|");
		test::eq(kind(r, "nested"), 3);
		test::eq(item(r, "secret"), null);                  // @private of another module
		test::eq(item(r, "mine"), null);                    // @local of another file
		r = complete("module app::util::deep;\nfn void f() { | }\n");
		test::eq(kind(r, "secret"), 3);                     // @private of the same module
		test::eq(item(r, "mine"), null);                    // still another file
		r = complete("module m;\nfn void here() @local {}\nfn void f() { he| }\n");
		test::eq(kind(r, "here"), 3);                       // @local of the same file
		r = in_body("app::|");
		test::eq(kind(r, "util"), 9);
		r = in_body("other::|");                            // not imported, but qualified
		test::eq(kind(r, "hidden"), 3);
		r = in_body("nowhere::|");
		test::eq(items(r).get_len(), 0);
	};
}

fn void members() @test
{
	open_lib();
	defer index::free_documents();
	@pool()
	{
		Object* r = in_body("Point p;\n\tp.|");            // broken: nothing after `.`
		test::eq(kind(r, "x"), 5);
		test::eq(detail(r, "x"), "int");
		test::eq(kind(r, "raw"), 5);                        // inside an anonymous union
		test::eq(kind(r, "len"), 2);                        // method
		test::eq(item(r, "add"), null);
		test::eq(item(r, "total"), null);

		r = in_body("Point p;\n\tp.l|");
		test::eq(items(r).get_len(), 1);
		r = in_body("Color.|");
		test::eq(kind(r, "RED"), 20);
		test::eq(kind(r, "GREEN"), 20);
		r = in_body("util::Point.|");
		test::eq(kind(r, "len"), 2);

		test::eq(items(in_body("total.|")).get_len(), 0);   // int has no members here
		test::eq(items(in_body("unknown.|")).get_len(), 0);
		test::eq(items(in_body("run(1).|")).get_len(), 0);  // needs type inference

		r = complete("module app::util;\nstruct Point { int x; }\nfn int Point.get(&self) { return self.|; }\n");
		test::eq(kind(r, "x"), 5);
		test::eq(kind(r, "get"), 2);
	};
}

fn void nothing_in_comments_and_literals() @test
{
	open_lib();
	defer index::free_documents();
	@pool()
	{
		test::eq(items(in_body("// to|")).get_len(), 0);
		test::eq(items(in_body("/* to| */")).get_len(), 0);
		test::eq(items(in_body("/* a /* b */ to| */")).get_len(), 0);
		test::eq(items(in_body("String s = \"to|\";")).get_len(), 0);
		test::eq(items(in_body("String s = \"to|")).get_len(), 0);   // unterminated
		test::eq(items(in_body("char c = 't|';")).get_len(), 0);
		test::eq(items(complete("module app;\n<*\n to|\n*>\nfn void f() {}\n")).get_len(), 0);
		test::@check(items(in_body("/* x */ to|")).get_len() > 0);   // after a closed comment
		test::@check(items(in_body("// x\n\tto|")).get_len() > 0);   // the line after a comment
		test::eq(features::completion(null), null);
		test::eq(features::completion(json::tparse(`{"textDocument":{"uri":"file:///none.c3"},"position":{"line":0,"character":0}}`)!!), null);
	};
}

<*
 With the standard library in CCU_STDLIB (set by `mise run test`): `io::pr` offers `printn`,
 and the unqualified list is capped.
*>
fn void completes_from_the_stdlib() @test
{
	index::init_documents();
	defer index::free_documents();
	lsp::position_utf16 = true;
	@pool()
	{
		String? root = env::tget_var("CCU_STDLIB");
		if (catch root)
		{
			io::eprintn("CCU_STDLIB is not set: skipping the stdlib completion test");
			return;
		}
		List{String} files;
		files.tinit();
		project::add_dir(tmem, root, true, &files);
		foreach (f : files) index::index_file(f)!!;
		Object* r = complete("module t;\nimport std::io;\nfn void main() { io::pr| }\n");
		test::eq(kind(r, "printn"), 3);
		test::eq(kind(r, "printfn"), 3);
		r = complete("module t;\nimport std::io;\nfn void main() { String s; s.tr| }\n");
		test::eq(kind(r, "trim"), 2);
		r = complete("module t;\nimport std::io;\nfn void main() { | }\n");
		test::eq(items(r).get_len(), index::MAX_CANDIDATES);
		test::eq(r.get_bool("isIncomplete")!!, true);
		test::eq(kind(complete("module t;\nimport std::io;\nfn void main() { std::| }\n"), "io"), 9);
	};
}
