module ccu::lsp::server_test;
import std::io, std::thread, std::collections::object, ccu::lsp;

fn int run(String input, ByteWriter* w, lsp::RequestFn symbols = null)
{
	ByteReader r;
	r.init(input);
	w.tinit();
	lsp::Server s = { .in = &r, .out = w };
	if (symbols)
	{
		s.requests.init(mem);
		s.requests.set("textDocument/documentSymbol", symbols);
	}
	int code = s.run();
	lsp::client = null;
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
	test::@check(w.str_view().contains(`"serverInfo":{"name":"ccu-lsp"`));
	test::@check(w.str_view().contains(`{"jsonrpc":"2.0","id":2,"result":null}`));
}

fn void requests_before_initialize_fail() @test
{
	ByteWriter w;
	int code = run("Content-Length: 44\r\n\r\n{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"shutdown\"}", &w);
	test::eq(code, 1);
	test::@check(w.str_view().contains(`"code":-32002`));
}

fn void negotiates_utf8_and_incremental_sync() @test
{
	ByteWriter w;
	String init = `{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{"general":{"positionEncodings":["utf-16","utf-8"]}}}}`;
	@pool()
	{
		run(string::tformat("Content-Length: %d\r\n\r\n%s", init.len, init), &w);
		test::@check(w.str_view().contains(`"positionEncoding":"utf-8"`));
		test::@check(w.str_view().contains(`"change":2`));
	};
	test::@check(!lsp::position_utf16);
	lsp::position_utf16 = true;
}

fn Object* no_symbols(Object* params) => object::new_array(tmem);

fn void dispatches_registered_requests() @test
{
	ByteWriter w;
	@pool()
	{
		run("Content-Length: 46\r\n\r\n{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\"}"
			"Content-Length: 63\r\n\r\n{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"textDocument/documentSymbol\"}", &w, &no_symbols);
		test::@check(w.str_view().contains(`"documentSymbolProvider":true`));
		test::@check(w.str_view().contains(`{"jsonrpc":"2.0","id":2,"result":[]}`));
	};
}

fn void announces_completion_options() @test
{
	ByteWriter w;
	ByteReader r;
	@pool()
	{
		String input = "Content-Length: 46\r\n\r\n{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"initialize\"}";
		r.init(input);
		w.tinit();
		lsp::Server s = { .in = &r, .out = &w };
		s.requests.init(mem);
		s.requests.set("textDocument/completion", &no_symbols);
		s.run();
		lsp::client = null;
		test::@check(w.str_view().contains(`"completionProvider":{"triggerCharacters":[".",":"]}`));
	};
}

fn void slow_initialize(Object* params, lsp::Config* config)
{
	thread::sleep_ms(100);   // the reader queues the requests and cancellations meanwhile
}

fn void cancelled_requests_are_answered_with_request_cancelled() @test
{
	ByteWriter w;
	ByteReader r;
	@pool()
	{
		String[] msgs = {
			`{"jsonrpc":"2.0","id":1,"method":"initialize"}`,
			`{"jsonrpc":"2.0","id":2,"method":"textDocument/documentSymbol"}`,
			`{"jsonrpc":"2.0","id":"three","method":"textDocument/documentSymbol"}`,
			`{"jsonrpc":"2.0","id":4,"method":"textDocument/documentSymbol"}`,
			`{"jsonrpc":"2.0","method":"$/cancelRequest","params":{"id":"three"}}`,
			`{"jsonrpc":"2.0","method":"$/cancelRequest","params":{"id":2}}`,
			`{"jsonrpc":"2.0","method":"$/cancelRequest","params":{"id":99}}`,
		};
		DString input;
		input.tinit();
		foreach (m : msgs) input.appendf("Content-Length: %d\r\n\r\n%s", m.len, m);
		r.init(input.str_view());
		w.tinit();
		lsp::Server s = { .in = &r, .out = &w, .on_initialize = &slow_initialize };
		s.requests.init(mem);
		s.requests.set("textDocument/documentSymbol", &no_symbols);
		s.run();
		lsp::client = null;
		String out = w.str_view();
		test::@check(out.contains(`{"jsonrpc":"2.0","id":4,"result":[]}`));
		test::@check(!out.contains(`{"jsonrpc":"2.0","id":2,"result":[]}`));
		test::@check(!out.contains(`{"jsonrpc":"2.0","id":"three","result":[]}`));
		test::eq(out.tsplit(`"code":-32800`).len, 3);
	};
}
