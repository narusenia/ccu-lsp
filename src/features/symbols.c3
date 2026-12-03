module ccu::features;
import std::collections::object, std::collections::list, ccu::lsp, ccu::index, ccu::syntax;

<*
 textDocument/documentSymbol: the declarations of an open document as a tree
 (members, enum values and interface methods under their type).
*>
fn Object* document_symbol(Object* params)
{
	Object* td = params ? params.get("textDocument") ?? null : null;
	String? uri = td ? td.get_string("uri") : NOT_FOUND~;
	if (catch uri) return null;
	index::Document*? doc = index::get_document(uri);
	if (catch doc) return null;
	Object* list = object::new_array(tmem);
	foreach (d : doc.ast.decls) add_symbol(list, doc, d);
	return list;
}

<*
 workspace/symbol: the indexed top-level declarations whose name contains the query (ASCII case
 ignored) as SymbolInformation, with the module as container.
*>
fn Object* workspace_symbol(Object* params)
{
	String query = params ? params.get_string("query") ?? "" : "";
	List{index::Symbol} found = index::symbols_matching(query);
	Object* list = object::new_array(tmem);
	foreach (s : found)
	{
		syntax::Decl* d = s.decl;
		Object* info = object::new_obj(tmem);
		info.set("name", d.parent.span.len ? string::tformat("%s.%s", s.source.ast.text(d.parent.span), d.name) : d.name);
		info.set("kind", symbol_kind(d) ?: 13);
		if (s.mod.len) info.set("containerName", s.mod);
		Object* loc = info.set("location", object::new_obj(tmem));
		loc.set("uri", s.source.uri);
		loc.set("range", range(s.source.ast.src, d.name_span.start, d.name_span.end()));
		list.push_object(info);
	}
	return list;
}

fn void add_symbol(Object* list, index::Document* doc, syntax::Decl* d) @private
{
	int kind = symbol_kind(d);
	if (!kind) return;
	syntax::Ast* ast = doc.ast;
	String name = d.name;
	if (d.parent.span.len) name = string::tformat("%s.%s", ast.text(d.parent.span), d.name);
	if (!name.len) name = d.kind == UNION ? "union" : d.kind == BITSTRUCT ? "bitstruct" : "struct";
	Object* s = object::new_obj(tmem);
	s.set("name", name);
	s.set("kind", kind);
	if (d.type.span.len) s.set("detail", ast.text(d.type.span));
	s.set("range", range(doc.text, d.span.start, d.span.end()));
	// selectionRange must lie inside range; anonymous members select their start.
	syntax::Span sel = d.name.len ? d.name_span : { d.span.start, 0 };
	s.set("selectionRange", range(doc.text, sel.start, sel.end()));
	if (d.children.len())
	{
		Object* children = object::new_array(tmem);
		foreach (c : d.children) add_symbol(children, doc, c);
		s.set("children", children);
	}
	list.push_object(s);
}

<*
 The LSP SymbolKind of a declaration, 0 for none.
*>
fn int symbol_kind(syntax::Decl* d) @private
{
	switch (d.kind)
	{
		case MODULE:
		case ALIAS_MODULE: return 2;   // Module
		case FUNC:
		case MACRO: return d.parent.span.len ? 6 : 12;   // Method, Function
		case STRUCT:
		case UNION:
		case BITSTRUCT: return 23;   // Struct
		case INTERFACE: return 11;
		case ENUM:
		case CONSTSET: return 10;
		case ENUM_VALUE: return 22;
		case FAULT:
		case CONST: return 14;
		case TYPEDEF: return 5;   // Class
		case ALIAS:
			// As in the lexer: foo and @foo are functions, FOO constants, Foo types.
			if (d.name[0] == '@' || (d.name[0] >= 'a' && d.name[0] <= 'z')) return 12;
			foreach (c : d.name) if (c >= 'a' && c <= 'z') return 5;
			return 14;
		case ATTRDEF: return 7;   // Property
		case VAR: return 13;
		case MEMBER: return 8;    // Field
		default: return 0;        // imports, parameters, $assert ...
	}
}
