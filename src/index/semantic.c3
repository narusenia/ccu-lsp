module ccu::index;
import std::collections::list, std::collections::map, ccu::syntax;

// Semantic tokens (REQ-FEAT-003): name tokens classified by the declaration they resolve to.

<*
 Token types, in the order of the legend `lsp::SEMANTIC_TOKEN_TYPES`.
*>
enum SemanticKind : char (String name)
{
	NAMESPACE   { "namespace" },
	TYPE        { "type" },
	STRUCT      { "struct" },
	ENUM        { "enum" },
	INTERFACE   { "interface" },
	PARAMETER   { "parameter" },
	VARIABLE    { "variable" },
	PROPERTY    { "property" },
	ENUM_MEMBER { "enumMember" },
	FUNCTION    { "function" },
	METHOD      { "method" },
	MACRO       { "macro" },
	DECORATOR   { "decorator" },
}

// Modifier bits, in the order of the legend `lsp::SEMANTIC_TOKEN_MODIFIERS`.
const char SEMANTIC_DECLARATION = 1;
const char SEMANTIC_READONLY = 2;

struct SemanticToken
{
	uint start;
	uint len;
	SemanticKind kind;
	char modifiers;
}

<*
 The kind of a name token that refers to `d`; `tok` tells aliases of types, constants and functions apart.
*>
fn SemanticKind? semantic_kind(syntax::Decl* d, syntax::TokenKind tok) @private
{
	switch (d.kind)
	{
		case MODULE:
		case ALIAS_MODULE: return NAMESPACE;
		case FUNC: return d.parent.span.len ? METHOD : FUNCTION;
		case MACRO: return MACRO;
		case STRUCT:
		case UNION:
		case BITSTRUCT: return STRUCT;
		case ENUM:
		case CONSTSET: return ENUM;
		case INTERFACE: return INTERFACE;
		case TYPEDEF: return TYPE;
		case ALIAS:
			switch (tok)
			{
				case TYPE_IDENT: return TYPE;
				case CONST_IDENT: return VARIABLE;
				case AT_IDENT: return MACRO;
				default: return FUNCTION;
			}
		case ATTRDEF: return DECORATOR;
		case CONST:
		case VAR: return VARIABLE;
		case MEMBER: return PROPERTY;
		case ENUM_VALUE:
		case FAULT: return ENUM_MEMBER;
		case PARAM:
		case BODY_PARAM: return PARAMETER;
		default: return NOT_FOUND~;
	}
}

fn SemanticToken? token_for(syntax::Decl* d, syntax::Token t, bool declaration) @private
{
	SemanticKind kind = semantic_kind(d, t.kind)!;
	char mods = declaration ? SEMANTIC_DECLARATION : 0;
	if (d.kind == CONST || (d.kind == ALIAS && t.kind == CONST_IDENT)) mods |= SEMANTIC_READONLY;
	return { t.start, t.len, kind, mods };
}

<*
 Declarations whose names are not found by resolution (members, enum values, parameters), by name offset.
*>
fn void collect_decls(HashMap{uint, syntax::Decl*}* out, syntax::Decl* d) @private
{
	if (d.name_span.len) out.set(d.name_span.start, d);
	foreach (p : d.params) collect_decls(out, p);
	foreach (c : d.children) collect_decls(out, c);
}

fn SemanticToken? classify(String uri, syntax::Ast* ast, syntax::Token[] toks, sz i, HashMap{uint, syntax::Decl*}* decls) @private
{
	syntax::Token t = toks[i];
	if (try d = decls.get(t.start)) return token_for(d, t, true);
	if (is_path_segment(toks, i)) return { t.start, t.len, NAMESPACE, 0 };
	Target target = target_of(ast, toks, i);
	List{Resolved} found = resolve_target(uri, ast, &target);
	if (found.len())
	{
		Resolved r = found[0];
		return token_for(r.decl, t, r.ast == ast && r.decl.name_span.start == t.start);
	}
	// Unresolved: only the lexically certain kinds; `@name` may be a macro or a built-in attribute.
	if (t.kind == TYPE_IDENT || t.kind == CT_TYPE_IDENT) return { t.start, t.len, TYPE, 0 };
	return NOT_FOUND~;
}

<*
 The semantic tokens of `ast` in source order. Temp allocations: call inside @pool.
 shortcut: names only; keywords, literals and comments are left to the editor's syntax highlighting.
*>
fn List{SemanticToken} semantic_tokens(String uri, syntax::Ast* ast)
{
	List{SemanticToken} out;
	out.tinit();
	HashMap{uint, syntax::Decl*} decls;
	decls.tinit();
	List{syntax::Span} paths;   // of `module` and `import`, in source order
	paths.tinit();
	foreach (d : ast.decls)
	{
		if (d.kind == MODULE || d.kind == IMPORT)
		{
			paths.push(d.name_span);
			continue;
		}
		collect_decls(&decls, d);
	}
	sz p = 0;
	syntax::Token[] toks = ast.lexed.tokens.array_view();
	foreach (i, t : toks)
	{
		if (!is_name(t.kind)) continue;
		while (p < paths.len() && paths[p].end() <= t.start) p++;
		if (p < paths.len() && paths[p].start <= t.start)
		{
			out.push({ t.start, t.len, NAMESPACE, 0 });
			continue;
		}
		SemanticToken? tok;
		@pool()   // resolution allocates per name; keep only the result
		{
			tok = classify(uri, ast, toks, i, &decls);
		};
		if (try tok) out.push(tok);
	}
	return out;
}
