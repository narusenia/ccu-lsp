module ccu::features;
import std::collections::object, std::collections::list, ccu::lsp, ccu::index;

<*
 textDocument/references: the Locations of the references to the declaration at the position,
 with the declaration itself when `context.includeDeclaration` is true; null if nothing resolves.
*>
fn Object* references(Object* params)
{
	if (!params) return null;
	Object*? text_doc = params.get("textDocument");
	Object*? pos = params.get("position");
	if (catch text_doc, pos) return null;
	String? uri = text_doc.get_string("uri");
	long? line = pos.get_long("line");
	long? character = pos.get_long("character");
	if (catch uri, line, character) return null;
	index::Document*? doc = index::get_document(uri);
	if (catch doc) return null;
	bool include_decl;
	if (try ctx = params.get("context")) include_decl = ctx.get_bool("includeDeclaration") ?? false;
	List{index::Location} found = index::references(uri, doc.ast, lsp::position_to_offset(doc.text, line, character), include_decl);
	if (!found.len()) return null;
	Object* list = object::new_array(tmem);
	foreach (l : found)
	{
		Object* loc = object::new_obj(tmem);
		loc.set("uri", l.uri);
		loc.set("range", range(l.ast.src, l.span.start, l.span.end()));
		list.push_object(loc);
	}
	return list;
}
