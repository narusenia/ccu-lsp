module ccu::features::c3c_diagnostics_test;
import std::io, std::encoding::json, std::collections::object, ccu::lsp, ccu::index, ccu::features, ccu::project;

fn void converts_c3c_positions() @test
{
	String text = "a\n\tString é = \"ü\"; int y = é;\r\nlast";
	sz off = features::line_col_offset(text, 2, 28);   // c3c columns count bytes from 1
	test::eq(text[off:3], "é;");
	test::eq(features::token_end(text, off), off + 2);
	test::eq(features::line_col_offset(text, 2, 99), text.index_of("\r\n")!!);
	test::eq(features::line_col_offset(text, 9, 1), text.len);
	sz semi = text.index_of(";")!!;
	test::eq(features::token_end(text, semi), semi + 1);
}

fn project::RunResult* result(String output)
{
	return alloc::new(mem, project::RunResult, { .alloc = mem, .output = output.copy(mem) });
}

<*
 Publications in `out`, by uri: the last one wins.
*>
fn Object* last_diagnostics(String out, String uri)
{
	Object* found = null;
	while (try i = out.index_of("Content-Length: "))
	{
		out = out[i..];
		sz body = out.index_of("\r\n\r\n")!! + 4;
		sz len = out["Content-Length: ".len..].tsplit("\r")[0].to_long()!!;
		Object* msg = json::tparse(out[body:len])!!;
		out = out[body + len..];
		Object* params = msg.get("params") ?? null;
		if (params && (params.get_string("uri") ?? "") == uri) found = params.get("diagnostics")!!;
	}
	return found;
}

fn void save_replaces_syntax_errors_and_clears_stale_files() @test
{
	index::init_documents();
	defer index::free_documents();
	features::configure_c3c("", "c3c", false);
	defer features::stop_c3c();
	lsp::position_utf16 = true;
	ByteWriter w;
	w.tinit();
	lsp::client = &w;
	defer lsp::client = null;
	@pool()
	{
		String dir = string::tformat("%s", path::tcwd()!!);
		String a = string::tformat("%s/build/c3c_flow_a.c3", dir);
		String b = string::tformat("%s/build/c3c_flow_b.c3", dir);
		file::save(b, "module b;\nfn void g() { é(); }\n")!!;
		defer (void)file::delete(b);
		String uri_a = index::path_to_uri(tmem, a);
		String uri_b = index::path_to_uri(tmem, b);
		Object* open = json::tparse(`{"textDocument":{"uri":"","version":3,"text":"module a;\nfn void f() { String s = 1; }\nint 5;"}}`)!!;
		open.get("textDocument")!!.set("uri", uri_a);
		features::did_open(open);   // own syntax error on line 3
		test::eq(last_diagnostics(w.str_view(), uri_a).get_len(), 1);
		features::c3c_trigger = uri_a.copy(mem);

		features::c3c_finished(result(string::tformat(
			"> BEGINLSP\n> LSPERR|error|\"%s\"|2|26|\"It is not possible to cast 'int' to 'String'.\"\n"
			"> LSPERR|warn|\"%s\"|2|15|\"'é' is deprecated.\"\n> ENDLSP-ERROR\n",
			a.treplace("\\", "\\\\"), b.treplace("\\", "\\\\"))), true);   // c3c escapes `\` of Windows paths
		Object* da = last_diagnostics(w.str_view(), uri_a);
		test::eq(da.get_len(), 1);
		Object* d = da.get_at(0);
		test::eq(d.get_string("message")!!, "It is not possible to cast 'int' to 'String'.");
		Object* start = d.get("range")!!.get("start")!!;
		test::eq(start.get_long("line")!!, 1);
		test::eq(start.get_long("character")!!, 25);
		test::eq(d.get("range")!!.get("end")!!.get_long("character")!!, 26);
		Object* db = last_diagnostics(w.str_view(), uri_b);   // closed: positions from disk
		test::eq(db.get_at(0).get_long("severity")!!, 2);
		test::eq(db.get_at(0).get("range")!!.get("end")!!.get_long("character")!!, 15);

		features::c3c_finished(result("> BEGINLSP\n> ENDLSP-OK\n"), true);
		test::eq(last_diagnostics(w.str_view(), uri_a).get_len(), 0);
		test::eq(last_diagnostics(w.str_view(), uri_b).get_len(), 0);

		features::c3c_finished(alloc::new(mem, project::RunResult, { .alloc = mem, .error = io::FILE_NOT_FOUND }), true);
		test::@check(w.str_view().contains("compiler diagnostics are off"));
		sz mark = w.str_view().len;
		features::c3c_finished(alloc::new(mem, project::RunResult, { .alloc = mem, .error = io::FILE_NOT_FOUND }), true);
		test::eq(w.str_view().len, mark);   // warned once
		features::did_close(json::tparse(string::tformat(`{"textDocument":{"uri":"%s"}}`, uri_a))!!);
	};
}
