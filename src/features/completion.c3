module ccu::features;
import std::collections::object, ccu::lsp, ccu::index, ccu::syntax;

<*
 textDocument/completion: a CompletionList for the position (REQ-FEAT-001), or null when the
 document is not open. See `index::complete` for how the context is found.
*>
fn Object* completion(Object* params)
{
	if (!params) return null;
	String? uri = params.get("textDocument").get_string("uri");
	Object*? pos = params.get("position");
	if (catch uri, pos) return null;
	index::Document*? doc = index::get_document(uri);
	long? line = pos.get_long("line");
	long? character = pos.get_long("character");
	if (catch doc, line, character) return null;
	sz offset = lsp::position_to_offset(doc.text, line, character);
	index::Completion found = index::complete(uri, doc.ast, offset);
	Object* items = object::new_array(tmem);
	foreach (c : found.items)
	{
		Object* item = object::new_obj(tmem);
		item.set("label", c.label);
		switch (c.kind)
		{
			case KEYWORD:
				item.set("kind", 14);
			case MODULE:
				item.set("kind", 9);
				item.set("detail", c.detail);
			case DECL:
				syntax::Decl* d = c.decl;
				int kind = completion_kind(d);
				if (kind) item.set("kind", kind);
				String detail = completion_detail(c.ast, d);
				if (detail.len) item.set("detail", detail);
				if (d.doc)
				{
					String doc_text = c.ast.text(d.doc.text).trim();
					if (doc_text.len) item.set("documentation", doc_text);
				}
		}
		items.push_object(item);
	}
	Object* result = object::new_obj(tmem);
	result.set("isIncomplete", found.incomplete);
	result.set("items", items);
	return result;
}

<*
 The LSP CompletionItemKind of a declaration, 0 for none.
*>
fn int completion_kind(syntax::Decl* d) @private
{
	switch (d.kind)
	{
		case FUNC:
		case MACRO: return d.parent.span.len ? 2 : 3;   // Method, Function
		case STRUCT:
		case UNION:
		case BITSTRUCT: return 22;   // Struct
		case INTERFACE: return 8;
		case ENUM:
		case CONSTSET: return 13;    // Enum
		case ENUM_VALUE: return 20;  // EnumMember
		case FAULT:
		case CONST: return 21;       // Constant
		case TYPEDEF: return 7;      // Class
		case ALIAS:
			// As in the lexer: foo and @foo are functions, FOO constants, Foo types.
			if (d.name[0] == '@' || (d.name[0] >= 'a' && d.name[0] <= 'z')) return 3;
			foreach (ch : d.name) if (ch >= 'a' && ch <= 'z') return 7;
			return 21;
		case ALIAS_MODULE: return 9;  // Module
		case ATTRDEF: return 10;      // Property
		case MEMBER: return 5;        // Field
		case VAR:
		case PARAM:
		case BODY_PARAM: return 6;    // Variable
		default: return 0;
	}
}

<*
 The written type of a variable, member or constant, else the signature; "" for enum values.
*>
fn String completion_detail(syntax::Ast* ast, syntax::Decl* d) @private
{
	switch (d.kind)
	{
		case VAR:
		case PARAM:
		case BODY_PARAM:
		case MEMBER:
		case CONST:
			return ast.text(d.type.span);
		case ENUM_VALUE:
			return "";
		default:
			return signature(ast, d);
	}
}
