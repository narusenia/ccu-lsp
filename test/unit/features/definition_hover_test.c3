module csq::features::definition_hover_test;
import std::encoding::json, std::collections::object, csq::lsp, csq::index, csq::features;

const String LIB = `module lib;
<*
 Adds two numbers.
 Second line.
 @param a : "first"
 @param b : "second"
 @require a > 0
 @return "the sum"
*>
fn int add(int a, int b)
{
	return a + b;
}
int counter = 5;
struct Point { int x; }
fn void twice() @if(env::LINUX) {}
fn void twice() @if(!env::LINUX) {}
`;

const String APP = "module app;\nimport lib;\nfn void main() { lib::add(1, 2); lib::counter++; lib::Point p; lib::twice(); }\n";

fn Object* request(String method, long character) @private
{
	return method == "definition"
		? features::definition(json::tparse(string::tformat(`{"textDocument":{"uri":"file:///app.c3"},"position":{"line":2,"character":%d}}`, character))!!)
		: features::hover(json::tparse(string::tformat(`{"textDocument":{"uri":"file:///app.c3"},"position":{"line":2,"character":%d}}`, character))!!);
}

fn String hover_text(long character) @private
{
	return request("hover", character).get("contents")!!.get_string("value")!!;
}

fn void definition_and_hover() @test
{
	index::init_documents();
	defer index::free_documents();
	lsp::position_utf16 = true;
	index::open_document("file:///lib.c3", 1, LIB);
	index::open_document("file:///app.c3", 1, APP);
	@pool()
	{
		long add = APP.index_of("add")!! - APP.index_of("fn void")!!;
		Object* locs = request("definition", add);
		test::eq(locs.get_len(), 1);
		Object* loc = locs.get_at(0);
		test::eq(loc.get_string("uri")!!, "file:///lib.c3");
		Object* start = loc.get("range")!!.get("start")!!;
		test::eq(start.get_long("line")!!, 9);
		test::eq(start.get_long("character")!!, 7);
		test::eq(hover_text(add), "```c3\nfn int add(int a, int b)\n```\n\nAdds two numbers.\nSecond line.\n\n"
			"@param a : \"first\"  \n@param b : \"second\"  \n@require a > 0  \n@return \"the sum\"");

		long counter = APP.index_of("counter")!! - APP.index_of("fn void")!!;
		test::eq(hover_text(counter), "```c3\nint counter\n```");
		long point = APP.index_of("Point")!! - APP.index_of("fn void")!!;
		test::eq(hover_text(point), "```c3\nstruct Point\n```");
		long twice = APP.index_of("twice")!! - APP.index_of("fn void")!!;
		test::eq(request("definition", twice).get_len(), 2);   // both `@if` variants

		test::eq(request("definition", 0), null);   // `fn` keyword
		test::eq(request("hover", 0), null);
		test::eq(features::definition(json::tparse(`{"textDocument":{"uri":"file:///none.c3"},"position":{"line":0,"character":0}}`)!!), null);
		test::eq(features::hover(null), null);
	};
}
