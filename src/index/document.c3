module csq::index;
import std::collections::map, csq::syntax;

struct Document
{
	String text;        // heap
	long version;
	syntax::Ast* ast;   // of `text`; owns its arena (ADR-0004)
}

HashMap{String, Document} documents;   // zero value would allocate from tmem: init_documents first

fn void init_documents() => documents.init(mem);

<*
 Opens a document, replacing it if already open. Copies `text`.
*>
fn void open_document(String uri, long version, String text)
{
	close_document(uri);
	documents.set(uri, { .text = text.copy(mem), .version = version, .ast = syntax::parse(text) });
}

<*
 Re-parses the whole text (REQ-CORE-002: no incremental parsing).
*>
fn void Document.reparse(&doc)
{
	doc.ast.free();
	doc.ast = syntax::parse(doc.text);
}

fn void Document.free(&doc) @private
{
	doc.text.free(mem);
	doc.ast.free();
}

fn Document*? get_document(String uri) => documents.get_ref(uri);

<*
 Replaces the bytes [start, end) with `new_text`.

 @require start <= end && end <= doc.text.len
*>
fn void Document.edit(&doc, sz start, sz end, String new_text)
{
	String old = doc.text;
	char[] buf = alloc::alloc_array(mem, char, old.len - (end - start) + new_text.len);
	buf[:start] = old[:start];
	buf[start:new_text.len] = new_text[..];
	buf[start + new_text.len..] = old[end..];
	doc.text = (String)buf;
	old.free(mem);
}

fn void close_document(String uri)
{
	if (try doc = documents.get(uri))
	{
		doc.free();
		documents.remove(uri);
	}
}

fn void free_documents()
{
	documents.@each(; String uri, Document doc)
	{
		doc.free();
	};
	documents.free();
	documents = {};
}
