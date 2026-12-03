module ccu::features;
import std::collections::object, std::collections::list, ccu::lsp, ccu::index;

<*
 textDocument/inlayHint: inferred types of untyped variables and parameter names of arguments
 inside the requested range.
*>
fn Object* inlay_hint(Object* params)
{
	if (!params) return null;
	Object*? td = params.get("textDocument");
	Object*? r = params.get("range");
	if (catch td, r) return null;
	String? uri = td.get_string("uri");
	if (catch uri) return null;
	index::Document*? doc = index::get_document(uri);
	if (catch doc) return null;
	sz start = offset_of(doc.text, r.get("start") ?? null);
	sz end = offset_of(doc.text, r.get("end") ?? null, doc.text.len);
	Object* list = object::new_array(tmem);
	foreach (h : index::inlay_hints(doc.source.uri, doc.ast, start, end))
	{
		Object* hint = object::new_obj(tmem);
		hint.set("position", position(doc.text, h.offset));
		hint.set("label", h.label);
		hint.set("kind", h.kind == TYPE ? 1 : 2);   // InlayHintKind Type, Parameter
		if (h.kind == PARAMETER) hint.set("paddingRight", true);
		list.push_object(hint);
	}
	return list;
}

fn sz offset_of(String text, Object* pos, sz fallback = 0) @private
{
	if (!pos) return fallback;
	long? line = pos.get_long("line");
	long? character = pos.get_long("character");
	if (catch line, character) return fallback;
	return lsp::position_to_offset(text, line, character);
}
