module ccu::index;
import std::collections::list, std::collections::map, std::collections::set, ccu::syntax;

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
	KEYWORD     { "keyword" },
	STRING      { "string" },
	NUMBER      { "number" },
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

<*
 The kind of a keyword or literal token; built-in types (`int`, `void`) are types.
*>
fn SemanticKind? lexical_kind(syntax::TokenKind k) @private
{
	switch (k)
	{
		case STRING:
		case CHAR_LITERAL:
		case BYTES: return STRING;
		case INTEGER:
		case REAL: return NUMBER;
		default:
			if (k.ordinal >= syntax::TokenKind.VOID.ordinal && k.ordinal <= syntax::TokenKind.UNTYPEDLIST.ordinal) return TYPE;
			if (k.ordinal >= syntax::TokenKind.ALIAS.ordinal && k.ordinal <= syntax::TokenKind.CT_VAARG.ordinal) return KEYWORD;
			return NOT_FOUND~;
	}
}

<*
 What the names of one source are classified with.
*>
struct Classifier @private
{
	String uri;
	syntax::Ast* ast;
	syntax::Token[] toks;
	HashMap{uint, syntax::Decl*} decls;   // declarations not found by resolution (members, enum values, parameters), by name offset
	HashSet{uint} attrs;                  // attribute names of those declarations, by offset
	HashSet{uint} iface_methods;          // interface methods of this source, by name offset
	HashSet{String} enum_values;          // enum values of the visible modules
}

fn void Classifier.collect(&self, syntax::Decl* d, bool in_interface = false)
{
	if (d.name_span.len) self.decls.set(d.name_span.start, d);
	if (in_interface && d.kind == FUNC) self.iface_methods.add(d.name_span.start);
	foreach (a : d.attrs)
	{
		sz at = self.ast.text(a.span).index_of_char('@') ?? 0;   // past a path: `mod::@attr`
		self.attrs.add(a.span.start + (uint)at);
	}
	foreach (p : d.params) self.collect(p);
	foreach (c : d.children) self.collect(c, d.kind == INTERFACE);
}

<*
 The enum values declared in the modules visible from `c`, for bare values such as `RED`.
*>
fn void Classifier.collect_enum_values(&self, Context* c)
{
	foreach (s : sources)
	{
		if (s.hidden) continue;
		String mod = "";
		foreach (d : s.ast.decls)
		{
			if (d.kind == MODULE) mod = d.name;
			if (d.kind != ENUM || !c.sees(mod)) continue;
			foreach (v : d.children) if (v.kind == ENUM_VALUE) self.enum_values.add(v.name);
		}
	}
}

fn SemanticToken? Classifier.token_for(&self, syntax::Decl* d, syntax::Ast* ast, syntax::Token t)
{
	SemanticKind kind = semantic_kind(d, t.kind)!;
	if (kind == FUNCTION && ast == self.ast && self.iface_methods.contains(d.name_span.start)) kind = METHOD;
	char mods = ast == self.ast && d.name_span.start == t.start ? SEMANTIC_DECLARATION : 0;
	if (d.kind == CONST || (d.kind == ALIAS && t.kind == CONST_IDENT)) mods |= SEMANTIC_READONLY;
	return { t.start, t.len, kind, mods };
}

fn SemanticToken? Classifier.classify(&self, sz i)
{
	syntax::Token t = self.toks[i];
	if (self.attrs.contains(t.start)) return { t.start, t.len, DECORATOR, 0 };
	switch (self.ast.text({ t.start, t.len }))
	{
		case "@public":
		case "@private":
		case "@local":
			return { t.start, t.len, DECORATOR, 0 };   // the parser turns these into visibility, not attributes
		default:
			break;
	}
	if (try d = self.decls.get(t.start)) return self.token_for(d, self.ast, t);
	if (is_path_segment(self.toks, i)) return { t.start, t.len, NAMESPACE, 0 };
	Target target = target_of(self.ast, self.toks, i);
	List{Resolved} found = resolve_target(self.uri, self.ast, &target);
	if (found.len()) return self.token_for(found[0].decl, found[0].ast, t);
	// Unresolved: only what is certain from the spelling. `@name` outside a declaration's attributes is skipped.
	if (t.kind == TYPE_IDENT || t.kind == CT_TYPE_IDENT) return { t.start, t.len, TYPE, 0 };
	// shortcut: matched by name only; another constant of the same name would be shown as an enum value.
	if (t.kind == CONST_IDENT && !target.path.len && !target.member && self.enum_values.contains(target.name)) return { t.start, t.len, ENUM_MEMBER, 0 };
	return NOT_FOUND~;
}

<*
 The semantic tokens of `ast` starting in the byte range [start, end), in source order.
 Temp allocations: call inside @pool.
 shortcut: comments are not tokens (the lexer skips them) and get no semantic token.
*>
fn List{SemanticToken} semantic_tokens(String uri, syntax::Ast* ast, sz start = 0, sz end = sz::max)
{
	List{SemanticToken} out;
	out.tinit();
	Classifier c = { .uri = uri, .ast = ast, .toks = ast.lexed.tokens.array_view() };
	c.decls.tinit();
	c.attrs.tinit();
	c.iface_methods.tinit();
	c.enum_values.tinit();
	List{syntax::Span} paths;   // of `module` and `import`, in source order
	paths.tinit();
	foreach (d : ast.decls)
	{
		if (d.kind == MODULE || d.kind == IMPORT)
		{
			paths.push(d.name_span);
			continue;
		}
		c.collect(d);
	}
	// shortcut: the imports of the last module; a file with several modules sees their union only partly.
	Context ctx = context_at(uri, ast, ast.src.len);
	c.collect_enum_values(&ctx);
	sz p = 0;
	foreach (i, t : c.toks)
	{
		if (t.start < start) continue;
		if (t.start >= end) break;
		if (try kind = lexical_kind(t.kind))
		{
			// shortcut: multi-line literals are skipped, as clients may not support multi-line tokens.
			if (!ast.text({ t.start, t.len }).contains("\n")) out.push({ t.start, t.len, kind, 0 });
			continue;
		}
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
			tok = c.classify(i);
		};
		if (try tok) out.push(tok);
	}
	return out;
}
