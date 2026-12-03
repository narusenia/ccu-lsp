module ccu::features;
import std::collections::object, ccu::lsp, ccu::index, ccu::syntax;

<*
 textDocument/signatureHelp: the signature of the function, macro or method whose argument list
 holds the cursor, with its parameters and the active one; null outside a call.
*>
fn Object* signature_help(Object* params)
{
	if (!params) return null;
	String? uri = params.get("textDocument").get_string("uri");
	Object*? pos = params.get("position");
	if (catch uri, pos) return null;
	index::Document*? doc = index::get_document(uri);
	if (catch doc) return null;
	long? line = pos.get_long("line");
	long? character = pos.get_long("character");
	if (catch line, character) return null;
	index::Call? call = index::call_at(uri, doc.ast, lsp::position_to_offset(doc.text, line, character));
	if (catch call) return null;
	syntax::Ast* ast = call.func.ast;
	syntax::Decl* d = call.func.decl;
	Object* sig = object::new_obj(tmem);
	sig.set("label", signature(ast, d));
	if (d.doc)
	{
		String text = ast.text(d.doc.text).trim();
		if (text.len) sig.set("documentation", text);
	}
	Object* list = sig.set("parameters", object::new_array(tmem));
	foreach (p : d.params)
	{
		Object* param = object::new_obj(tmem);
		param.set("label", ast.text(p.span).trim());   // a substring of the signature label
		if (d.doc)
		{
			foreach (dp : d.doc.params)
			{
				if (dp.name != p.name || !dp.description.len) continue;
				String text = ast.text(dp.description).trim();
				if (text.len >= 2 && text[0] == '"' && text[^1] == '"') text = text[1:text.len - 2];
				param.set("documentation", text);
			}
		}
		list.push_object(param);
	}
	Object* result = object::new_obj(tmem);
	result.set("signatures", object::new_array(tmem)).push_object(sig);
	result.set("activeSignature", 0);
	if (call.active < d.params.len()) result.set("activeParameter", call.active);
	return result;
}
