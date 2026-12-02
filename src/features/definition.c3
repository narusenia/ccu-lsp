module ccu::features;
import std::collections::object, std::collections::list, ccu::lsp, ccu::index;

<*
 Resolves the name at the position of a TextDocumentPositionParams. Temp allocations: call inside @pool.
*>
fn List{index::Resolved}? resolve_at(Object* params) @private
{
	if (!params) return NOT_FOUND~;
	String uri = params.get("textDocument")!.get_string("uri")!;
	Object* pos = params.get("position")!;
	index::Document* doc = index::get_document(uri)!;
	sz offset = lsp::position_to_offset(doc.text, pos.get_long("line")!, pos.get_long("character")!);
	return index::resolve(uri, doc.ast, offset);
}

<*
 textDocument/definition: the Locations of the declarations the name at the position refers to
 (several for duplicate definitions, e.g. in `$if` branches), or null.
*>
fn Object* definition(Object* params)
{
	List{index::Resolved}? found = resolve_at(params);
	if (catch found) return null;
	if (!found.len()) return null;
	Object* list = object::new_array(tmem);
	foreach (r : found)
	{
		Object* loc = object::new_obj(tmem);
		loc.set("uri", r.uri);
		loc.set("range", range(r.ast.src, r.decl.name_span.start, r.decl.name_span.end()));
		list.push_object(loc);
	}
	return list;
}
