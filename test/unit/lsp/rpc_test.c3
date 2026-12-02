module ccu::lsp::rpc_test @test;
import std::io, ccu::lsp;

fn void reads_two_messages()
{
	ByteReader r;
	r.init("Content-Length: 2\r\nContent-Type: x\r\n\r\n{}Content-Length: 3\r\n\r\n[1]");
	String a = lsp::read_message(mem, &r)!!;
	defer a.free(mem);
	String b = lsp::read_message(mem, &r)!!;
	defer b.free(mem);
	test::eq(a, "{}");
	test::eq(b, "[1]");
	test::@error(lsp::read_message(mem, &r), io::EOF);
}

fn void rejects_bad_headers()
{
	ByteReader r;
	r.init("Content-Type: x\r\n\r\n{}");
	test::@error(lsp::read_message(mem, &r), lsp::MISSING_CONTENT_LENGTH);
	r.init("Content-Length: -1\r\n\r\n");
	test::@error(lsp::read_message(mem, &r), lsp::BAD_CONTENT_LENGTH);
	r.init("Content-Length: 5\r\n\r\n{}");
	test::@error(lsp::read_message(mem, &r), io::UNEXPECTED_EOF);
}

fn void writes_header_and_body()
{
	ByteWriter w;
	w.tinit();
	lsp::write_message(&w, "{}")!!;
	test::eq(w.str_view(), "Content-Length: 2\r\n\r\n{}");
}
