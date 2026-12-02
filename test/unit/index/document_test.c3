module ccu::index::document_test @test;
import ccu::index;

fn void open_edit_close()
{
	index::init_documents();
	defer index::free_documents();
	index::open_document("file:///a.c3", 1, "fn void f() {}");
	index::Document* d = index::get_document("file:///a.c3")!!;
	d.edit(8, 9, "main");
	test::eq(d.text, "fn void main() {}");
	d.edit(0, 0, "// x\n");
	d.edit(d.text.len, d.text.len, "\n");
	test::eq(d.text, "// x\nfn void main() {}\n");
	index::open_document("file:///a.c3", 2, "reopened");
	test::eq(index::get_document("file:///a.c3")!!.text, "reopened");
	index::close_document("file:///a.c3");
	test::@error(index::get_document("file:///a.c3"), NOT_FOUND);
	index::open_document("file:///b.c3", 1, "leak check");
	index::Document* b = index::get_document("file:///b.c3")!!;
	b.edit(0, b.text.len, "");
	test::eq(b.text, "");
	b.edit(0, 0, "x");
	test::eq(b.text, "x");
}
