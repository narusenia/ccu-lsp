module csq::features::symbols_test;
import std::encoding::json, std::collections::object, csq::lsp, csq::index, csq::features;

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
