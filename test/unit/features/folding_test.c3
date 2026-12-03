module ccu::features::folding_test;
import std::collections::object, std::encoding::json;
import ccu::lsp, ccu::index, ccu::features;

const String SRC = `module app;
import std::io;
import std::collections::list;

<*
 Point.
*>
struct Point
{
	int x;
}

fn void f(int n)
{
	if (n > 0)
	{
		io::printn("x");
	}
	switch (n)
	{
		case 1:
			n++;
			n++;
		default:
			break;
	}
}
fn void g() {}
`;

<*
 The folding ranges of SRC as "start-end[:kind]" separated by spaces.
*>
fn String ranges() @private
{
	Object* r = features::folding_range(json::tparse(`{"textDocument":{"uri":"file:///w/f.c3"}}`)!!);
	DString out;
	out.tinit();
	for (sz i = 0; i < r.get_len(); i++)
	{
		Object* x = r.get_at(i);
		if (i) out.append(" ");
		out.appendf("%d-%d", x.get_long("startLine")!!, x.get_long("endLine")!!);
		if (try kind = x.get_string("kind")) out.appendf(":%s", kind);
	}
	return out.str_view();
}

fn void folding_ranges() @test
{
	index::init_documents();
	defer index::free_documents();
	index::open_document("file:///w/f.c3", 1, SRC);
	@pool()
	{
		test::eq(ranges(), "1-2:imports 4-6:comment 7-10 12-26 15-17 18-25 20-22 23-24");
		test::eq(features::folding_range(null), null);
	};
}
