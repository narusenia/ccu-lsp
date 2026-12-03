module ccu::features::semantic_tokens_test;
import std::collections::object, std::encoding::json;
import ccu::lsp, ccu::index, ccu::features;

const String SRC = `module app;
import std::io;
enum Color { RED }
struct Point { int x; }
const int LIMIT = 1;
fn int Point.get(&self) => self.x;
macro @twice(#e) => #e + #e;
fn void run(Point p)
{
	Color c = RED;
	int n = p.get() + p.x + LIMIT;
	String s = "é"; int y = n;
	unknown(Missing);
}
`;

<*
 The tokens of SRC as "line:col len type[+mod...]" separated by " | ".
*>
fn String tokens() @private
{
	Object* r = features::semantic_tokens_full(json::tparse(`{"textDocument":{"uri":"file:///w/main.c3"}}`)!!);
	Object* data = r.get("data")!!;
	DString out;
	out.tinit();
	long line;
	long col;
	for (sz i = 0; i < data.get_len(); i += 5)
	{
		long dl = data.get_long_at(i)!!;
		long dc = data.get_long_at(i + 1)!!;
		line += dl;
		col = dl ? dc : col + dc;
		long mods = data.get_long_at(i + 4)!!;
		if (i) out.append(" | ");
		out.appendf("%d:%d %d %s", line, col, data.get_long_at(i + 2)!!, lsp::SEMANTIC_TOKEN_TYPES[data.get_long_at(i + 3)!!]);
		foreach (b, m : lsp::SEMANTIC_TOKEN_MODIFIERS) if (mods & (1L << b)) out.appendf("+%s", m);
	}
	return out.str_view();
}

fn void legend_matches_kinds() @test
{
	test::eq(lsp::SEMANTIC_TOKEN_TYPES.len, index::SemanticKind::len);
	foreach (k : index::SemanticKind::values) test::eq(lsp::SEMANTIC_TOKEN_TYPES[k.ordinal], k.name);
}

fn void semantic_tokens() @test
{
	index::init_documents();
	defer index::free_documents();
	lsp::position_utf16 = true;
	index::open_document("file:///w/main.c3", 1, SRC);
	@pool()
	{
		test::eq(tokens(),
			"0:7 3 namespace | 1:7 3 namespace | 1:12 2 namespace"
			" | 2:5 5 enum+declaration | 2:13 3 enumMember+declaration"
			" | 3:7 5 struct+declaration | 3:19 1 property+declaration"
			" | 4:10 5 variable+declaration+readonly"
			" | 5:7 5 struct | 5:13 3 method+declaration | 5:18 4 parameter+declaration | 5:27 4 parameter | 5:32 1 property"
			" | 6:6 6 macro+declaration | 6:13 2 parameter+declaration | 6:20 2 parameter | 6:25 2 parameter"
			" | 7:8 3 function+declaration | 7:12 5 struct | 7:18 1 parameter+declaration"
			" | 9:1 5 enum | 9:7 1 variable+declaration"   // shortcut: a bare enum value (`RED`) is not resolved
			" | 10:5 1 variable+declaration | 10:9 1 parameter | 10:11 3 method | 10:19 1 parameter | 10:21 1 property | 10:25 5 variable+readonly"
			" | 11:1 6 type | 11:8 1 variable+declaration | 11:21 1 variable+declaration | 11:25 1 variable"   // after a 2-byte `é`
			" | 12:9 7 type");
		test::eq(features::semantic_tokens_full(null), null);
	};
}
