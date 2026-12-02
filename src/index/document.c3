module csq::index;
import std::collections::map, csq::syntax;

struct Document
{
	String text;        // heap
	long version;
	syntax::Ast* ast;   // of `text`; owns its arena (ADR-0004)
	Source* source;     // its entry in the symbol index
}

HashMap{String, Document} documents;   // zero value would allocate from tmem: init_documents first

<*
 Initializes the open documents and the symbol index.
*>
fn void init_documents()
{
	documents.init(mem);
	init_index();
}

<*
 Opens a document, replacing it if already open. Copies `text`.
*>
fn void open_document(String uri, long version, String text)
{
	close_document(uri);
	syntax::Ast* ast = syntax::parse(text);
	documents.set(uri, { .text = text.copy(mem), .version = version, .ast = ast, .source = index_open(uri, ast) });
}

<*
 Re-parses the whole text (REQ-CORE-002: no incremental parsing).
*>
fn void Document.reparse(&doc)
{
	syntax::Ast* old = doc.ast;
	doc.ast = syntax::parse(doc.text);
	reindex_open(doc.source, old, doc.ast);
	old.free();
}

fn void Document.free(&doc)
{
	unindex_open(doc.source);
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
	free_index();
}
