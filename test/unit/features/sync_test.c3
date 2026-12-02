module csq::features::sync_test @test;
import std::encoding::json, csq::lsp, csq::index, csq::features;

fn void open_change_close()
{
	index::init_documents();
	defer index::free_documents();
	lsp::position_utf16 = true;
	@pool()
	{
		features::did_open(json::tparse(`{"textDocument":{"uri":"u","version":1,"text":"é = 1;\nx"}}`)!!);
		features::did_change(json::tparse(`{"textDocument":{"uri":"u","version":2},"contentChanges":[
			{"range":{"start":{"line":0,"character":4},"end":{"line":0,"character":5}},"text":"42"},
			{"range":{"start":{"line":1,"character":0},"end":{"line":1,"character":1}},"text":"y"}]}`)!!);
	};
	index::Document* d = index::get_document("u")!!;
	test::eq(d.text, "é = 42;\ny");
	test::eq(d.version, 2);
	@pool()
	{
		features::did_change(json::tparse(`{"textDocument":{"uri":"u","version":3},"contentChanges":[{"text":"full"}]}`)!!);
		test::eq(index::get_document("u")!!.text, "full");
		features::did_change(json::tparse(`{"textDocument":{"uri":"u"},"contentChanges":[
			{"range":{"start":{"line":0,"character":3},"end":{"line":0,"character":1}},"text":"bad"}]}`)!!);
		test::eq(index::get_document("u")!!.text, "full");
		features::did_close(json::tparse(`{"textDocument":{"uri":"u"}}`)!!);
	};
	test::@error(index::get_document("u"), NOT_FOUND);
}
