module ccu::features;
import std::collections::object, std::collections::list, ccu::lsp, ccu::index, ccu::syntax;

<*
 Collects folding ranges of one document; lines come from a table of line starts.
*>
struct Folder @private
{
	String text;
	List{sz} line_starts;
	Object* list;
	long last_start;   // the start line of the last range added, to drop duplicates
	long last_end;
}

fn long Folder.line(&self, sz offset)
{
	sz lo = 0;
	sz hi = self.line_starts.len();
	while (hi - lo > 1)
	{
		sz mid = (lo + hi) / 2;
		if (self.line_starts[mid] <= offset)
		{
			lo = mid;
		}
		else
		{
			hi = mid;
		}
	}
	return lo;
}

<*
 Adds the lines of `span` as a range when it spans several lines.
*>
fn void Folder.add(&self, syntax::Span span, String kind = "")
{
	if (!span.len) return;
	long start = self.line(span.start);
	long end = self.line((sz)span.end() - 1);
	if (end <= start || (start == self.last_start && end == self.last_end)) return;
	self.last_start = start;
	self.last_end = end;
	Object* r = object::new_obj(tmem);
	r.set("startLine", start);
	r.set("endLine", end);
	if (kind.len) r.set("kind", kind);
	self.list.push_object(r);
}

<*
 The declaration without its doc contract: from its name's line to its end.
*>
fn syntax::Span after_doc(syntax::Decl* d) @private
{
	if (!d.doc || !d.name_span.len || d.name_span.start < d.span.start) return d.span;
	uint start = d.name_span.start;   // the name's line: the doc contract is folded on its own
	return { start, d.span.end() - start };
}

fn void Folder.decl(&self, syntax::Decl* d)
{
	if (!d) return;
	if (d.doc) self.add(d.doc.span, "comment");
	switch (d.kind)
	{
		case FUNC:
		case MACRO:
			self.add(after_doc(d));
			if (d.body) foreach (child : d.body.stmts) self.stmt(child);   // the body block is the declaration's range
		case STRUCT:
		case UNION:
		case BITSTRUCT:
		case ENUM:
		case CONSTSET:
		case FAULT:
		case INTERFACE:
			self.add(after_doc(d));
			foreach (c : d.children) self.decl(c);
		default:
			self.add(after_doc(d));
	}
}

fn void Folder.stmt(&self, syntax::Stmt* s)
{
	if (!s) return;
	if (s.kind == COMPOUND || s.kind == SWITCH || s.kind == CASE || s.kind == DEFAULT) self.add(s.span);
	foreach (child : s.stmts) self.stmt(child);
	self.stmt(s.body);
	self.stmt(s.else_body);
}

<*
 textDocument/foldingRange: multi-line declarations, statement blocks, `case` bodies, doc
 contracts and runs of imports.
*>
fn Object* folding_range(Object* params)
{
	Object* td = params ? params.get("textDocument") ?? null : null;
	String? uri = td ? td.get_string("uri") : NOT_FOUND~;
	if (catch uri) return null;
	index::Document*? doc = index::get_document(uri);
	if (catch doc) return null;
	Folder f = { .text = doc.text, .list = object::new_array(tmem), .last_start = -1 };
	f.line_starts.tinit();
	f.line_starts.push(0);
	foreach (i, c : doc.text) if (c == '\n') f.line_starts.push(i + 1);
	syntax::Span imports;
	foreach (d : doc.ast.decls)
	{
		if (d.kind == IMPORT)
		{
			imports = imports.len ? { imports.start, d.span.end() - imports.start } : d.span;
			continue;
		}
		f.add(imports, "imports");
		imports = {};
		f.decl(d);
	}
	f.add(imports, "imports");
	return f.list;
}
