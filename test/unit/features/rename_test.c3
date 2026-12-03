module ccu::features::rename_test;
import std::collections::object, std::encoding::json;
import ccu::lsp, ccu::index, ccu::features;

const String LIB = `module app::util;
fn int add(int a, int b) => a + b;
`;

const String MAIN = `module app;
import app::util, sample::shapes;
fn int run()
{
	int total = add(1, 2);
	Circle c;
	return total + util::add(total, 3);
}
`;

const String MAIN_URI = "file:///w/main.c3";

fn Object* params(String needle, String new_name) @private
{
	sz at = MAIN.index_of(needle)!!;
	sz line;
	sz line_start;
	foreach (i, c : MAIN[:at])
	{
		if (c != '\n') continue;
		line++;
		line_start = i + 1;
	}
	return json::tparse(string::tformat(`{"textDocument":{"uri":"%s"},"position":{"line":%d,"character":%d},"newName":"%s"}`,
		MAIN_URI, line, at - line_start, new_name))!!;
}

<*
 The number of edits per file of the rename at `needle`, as "file:count" sorted by uri, or "null".
*>
fn String edits(String needle, String new_name) @private
{
	Object* r = features::rename(params(needle, new_name));
	if (!r) return "null";
	Object* changes = r.get("changes")!!;
	DString out;
	out.tinit();
	foreach (uri : (String[]){ "file:///w/main.c3", "file:///w/util.c3" })
	{
		Object* list = changes.get(uri) ?? null;
		if (!list) continue;
		if (out.len()) out.append(" ");
		out.appendf("%s:%d", uri[uri.rindex_of_char('/')!! + 1..], list.get_len());
		test::eq(list.get_at(0).get_string("newText")!!, new_name);
	}
	return out.str_view();
}

fn void rename() @test
{
	index::init_documents();
	defer index::free_documents();
	lsp::position_utf16 = true;
	index::open_document("file:///w/util.c3", 1, LIB);
	index::open_document(MAIN_URI, 1, MAIN);
	index::index_file("test/fixtures/sample/src/shapes.c3")!!;   // on disk, outside any workspace
	@pool()
	{
		test::eq(edits("total", "sum"), "main.c3:3");
		test::eq(edits("add(", "plus"), "main.c3:2 util.c3:1");
		// The new name must be one name of the same kind.
		test::eq(edits("total", "Sum"), "null");
		test::eq(edits("total", "a b"), "null");
		test::eq(edits("total", "return"), "null");
		test::eq(edits("total", ""), "null");
		// Declarations outside the workspace are not renamed.
		test::eq(edits("Circle", "Round"), "null");
		Object* r = features::prepare_rename(params("add(", ""));
		test::eq(r.get("start")!!.get_long("character")!!, 13);
		test::eq(r.get("end")!!.get_long("character")!!, 16);
		test::eq(features::prepare_rename(params("{", "")), null);
	};
}
