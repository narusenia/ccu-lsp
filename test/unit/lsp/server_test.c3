module csq::lsp::server_test;
import std::io, csq::lsp;

fn int run(String input, ByteWriter* w)
{
	ByteReader r;
	r.init(input);
	w.tinit();
	lsp::Server s = { .in = &r, .out = w };
	int code = s.run();
	lsp::log_client = null;
	return code;
}

fn void shutdown_then_exit_returns_zero() @test
{
	ByteWriter w;
	int code = run(
		"Content-Length: 46\r\n\r\n{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\"}"
		"Content-Length: 44\r\n\r\n{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"shutdown\"}"
		"Content-Length: 33\r\n\r\n{\"jsonrpc\":\"2.0\",\"method\":\"exit\"}", &w);
	test::eq(code, 0);
	test::@check(w.str_view().contains(`"serverInfo":{"name":"csq-lsp"`));
	test::@check(w.str_view().contains(`{"jsonrpc":"2.0","id":2,"result":null}`));
}

fn void requests_before_initialize_fail() @test
{
	ByteWriter w;
	int code = run("Content-Length: 44\r\n\r\n{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"shutdown\"}", &w);
	test::eq(code, 1);
	test::@check(w.str_view().contains(`"code":-32002`));
}
