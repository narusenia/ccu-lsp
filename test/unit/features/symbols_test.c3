module ccu::features::symbols_test;
import std::encoding::json, std::collections::object, ccu::lsp, ccu::index, ccu::features;

<*
 The symbol named `name` anywhere in the tree, or null.
*>
fn Object* find(Object* list, String name) @private
{
	for (sz i = 0; i < list.get_len(); i++)
	{
		Object* s = list.get_at(i);
		if (try n = s.get_string("name") && n == name) return s;
		Object* children = s.get("children") ?? null;
		if (!children) continue;
		Object* found = find(children, name);
		if (found) return found;
	}
	return null;
}

fn int kind_of(Object* list, String name) @private
{
	Object* s = find(list, name);
	return s ? s.get_int("kind") ?? -1 : -1;
}

fn long at(Object* s, String range, String end, String field) @private
{
	return s.get(range)!!.get(end)!!.get_long(field)!!;
}

fn void outline_of_a_document() @test
{
	index::init_documents();
	defer index::free_documents();
	lsp::position_utf16 = true;
	@pool()
	{
		features::did_open(json::tparse(`{"textDocument":{"uri":"u","version":1,"text":"module m;\nstruct Foo\n{\n\tint x;\n\tunion { int a; }\n}\nfn int Foo.get(&self) => self.x;\nalias Cb = fn void();\nenum Color : char { A, B }\nimport std::io;"}}`)!!);
		Object* syms = features::document_symbol(json::tparse(`{"textDocument":{"uri":"u"}}`)!!);
		test::eq(syms.get_len(), 5);   // m, Foo, Foo.get, Cb, Color: no import
		test::eq(kind_of(syms, "m"), 2);
		test::eq(kind_of(syms, "Foo"), 23);
		test::eq(kind_of(syms, "x"), 8);
		test::eq(find(syms, "x").get_string("detail")!!, "int");
		test::eq(kind_of(syms, "union"), 23);
		test::eq(kind_of(syms, "a"), 8);
		test::eq(kind_of(syms, "Foo.get"), 6);
		test::eq(kind_of(syms, "Cb"), 5);
		test::eq(kind_of(syms, "A"), 22);
		Object* foo = find(syms, "Foo");
		test::eq(at(foo, "range", "start", "line"), 1);
		test::eq(at(foo, "range", "end", "line"), 5);
		test::eq(at(foo, "selectionRange", "start", "character"), 7);
		test::eq(at(foo, "selectionRange", "end", "character"), 10);
		test::eq(features::document_symbol(json::tparse(`{"textDocument":{"uri":"none"}}`)!!), null);
	};
}

fn void workspace_symbols() @test
{
	index::init_documents();
	defer index::free_documents();
	lsp::position_utf16 = true;
	index::open_document("file:///w/a.c3", 1, "module app::geo;\nstruct Point { int x; }\nfn int Point.len(&self) => 0;\nfn void draw_point() {}\n");
	index::open_document("file:///w/b.c3", 1, "module app;\nconst int POINTS = 3;\nfn void other() {}\n");
	@pool()
	{
		Object* r = features::workspace_symbol(json::tparse(`{"query":"point"}`)!!);
		test::eq(r.get_len(), 3);   // Point, draw_point, POINTS; not the member x or Point.len
		Object* p = find(r, "Point");
		test::eq(p.get_int("kind")!!, 23);
		test::eq(p.get_string("containerName")!!, "app::geo");
		test::eq(p.get("location")!!.get_string("uri")!!, "file:///w/a.c3");
		test::eq(at(p.get("location")!!, "range", "start", "line"), 1);
		test::eq(at(p.get("location")!!, "range", "start", "character"), 7);
		test::eq(kind_of(r, "POINTS"), 14);
		r = features::workspace_symbol(json::tparse(`{"query":"len"}`)!!);
		test::eq(kind_of(r, "Point.len"), 6);
		test::eq(features::workspace_symbol(json::tparse(`{"query":""}`)!!).get_len(), 5);
		test::eq(features::workspace_symbol(json::tparse(`{"query":"nothing"}`)!!).get_len(), 0);
	};
}
