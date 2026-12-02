module ccu::index;
import std::collections::list, std::collections::set, ccu::syntax;

const sz MAX_CANDIDATES = 500;

enum CandidateKind : char
{
	DECL,
	KEYWORD,
	MODULE,
}

<*
 A completion candidate: a declaration, a keyword or a module path segment.
*>
struct Candidate
{
	CandidateKind kind;
	String label;
	syntax::Decl* decl;   // DECL only
	syntax::Ast* ast;     // the source of `decl`
	String detail;        // MODULE: the full module path
}

<*
 The candidates at a position, filtered by the typed prefix, unique by label and capped.
*>
struct Completion
{
	String prefix;
	List{Candidate} items;
	HashSet{String} seen;
	bool incomplete;      // candidates were dropped by the cap
}

fn void Completion.add(&self, Candidate c)
{
	if (!c.label.len || !c.label.starts_with(self.prefix)) return;
	if (self.seen.contains(c.label)) return;
	if (self.items.len() >= MAX_CANDIDATES)
	{
		self.incomplete = true;
		return;
	}
	self.seen.add(c.label);
	self.items.push(c);
}

fn void Completion.add_decl(&self, syntax::Decl* d, syntax::Ast* ast)
{
	self.add({ .kind = DECL, .label = d.name, .decl = d, .ast = ast });
}

fn bool is_keyword(syntax::TokenKind k) @inline @private
{
	return k.ordinal >= syntax::TokenKind.VOID.ordinal && k.ordinal <= syntax::TokenKind.CT_VAARG.ordinal;
}

<*
 True when the end of `gap`, text between tokens, is inside a `//` or (nested) block comment.
*>
fn bool ends_in_comment(String gap) @private
{
	bool line;
	int depth;
	for (sz j = 0; j < gap.len; j++)
	{
		char next = j + 1 < gap.len ? gap[j + 1] : 0;
		if (line)
		{
			if (gap[j] == '\n') line = false;
			continue;
		}
		if (gap[j] == '/' && next == '*')
		{
			depth++;
			j++;
		}
		else if (depth && gap[j] == '*' && next == '/')
		{
			depth--;
			j++;
		}
		else if (!depth && gap[j] == '/' && next == '/')
		{
			line = true;
		}
	}
	return line || depth > 0;
}

<*
 True when `offset` is inside string or character literal token `t`; an unterminated one
 (an INVALID token starting with a quote) runs to its end.
*>
fn bool in_literal(syntax::Ast* ast, syntax::Token t, sz offset) @private
{
	sz end = (sz)t.start + t.len;
	switch (t.kind)
	{
		case STRING:
		case CHAR_LITERAL:
		case BYTES:
			return offset > t.start && offset < end;
		case INVALID:
			char c = ast.src[t.start];
			return (c == '"' || c == '\'' || c == '`') && offset > t.start && offset <= end;
		default:
			return false;
	}
}

<*
 Completion candidates at `offset`. The context is found from the tokens before the cursor,
 so it works while the statement being typed does not parse:
 `path::prefix` gives the declarations and sub-modules of the matching modules,
 `recv.prefix` the members and methods of the receiver's type when its type is written,
 anything else the locals, visible globals, keywords and module qualifiers.
 Inside comments, literals and doc contracts there are none.
 Temp allocations: call inside @pool.
*>
fn Completion complete(String uri, syntax::Ast* ast, sz offset)
{
	Completion out;
	out.items.tinit();
	out.seen.tinit();
	syntax::Token[] toks = ast.lexed.tokens.array_view();
	sz n;        // tokens starting before the cursor
	int docs;
	foreach (t : toks)
	{
		if (t.kind == EOF || t.start >= offset) break;
		if (t.kind == DOCS_START) docs++;
		if (t.kind == DOCS_END) docs--;
		n++;
	}
	if (docs > 0) return out;
	sz op = n - 1;     // the token before the name being typed
	if (n)
	{
		syntax::Token prev = toks[n - 1];
		sz end = (sz)prev.start + prev.len;
		if (in_literal(ast, prev, offset)) return out;
		if (offset <= end)
		{
			if (!is_name(prev.kind) && !is_keyword(prev.kind))
			{
				if (offset < end) return out;   // inside an operator or a number
			}
			else
			{
				out.prefix = ast.src[prev.start:offset - prev.start];
				op--;
			}
		}
		else if (ends_in_comment(ast.src[end:offset - end]))
		{
			return out;
		}
	}
	else if (ends_in_comment(ast.src[:offset]))
	{
		return out;
	}
	Context c = context_at(uri, ast, offset);
	if (op >= 0 && toks[op].kind == SCOPE)
	{
		String path = path_before(ast, toks, op + 1);
		if (path.len) complete_path(&out, &c, path);
		return out;
	}
	if (op >= 1 && toks[op].kind == DOT)
	{
		syntax::Token r = toks[op - 1];
		if (r.kind == IDENT || r.kind == TYPE_IDENT)
		{
			complete_member(&out, &c, ast.text({ r.start, r.len }), path_before(ast, toks, op - 1));
		}
		return out;
	}
	complete_plain(&out, &c);
	return out;
}

<*
 The members, enum values and interface methods of a type, entering anonymous members.
*>
fn void add_children(Completion* out, syntax::Decl* type, syntax::Ast* ast)
{
	foreach (child : type.children)
	{
		if (child.name.len)
		{
			out.add_decl(child, ast);
		}
		else
		{
			add_children(out, child, ast);
		}
	}
}

fn void complete_member(Completion* out, Context* c, String recv, String recv_path) @private
{
	List{Resolved} types;
	types.tinit();
	String type_name = receiver_type(c, recv, recv_path, &types);
	if (!type_name.len) return;
	foreach (r : types) add_children(out, r.decl, r.ast);
	String prefix = out.prefix;
	symbols.@each(; String name, List{Symbol} list)
	{
		if (name.starts_with(prefix))
		{
			foreach (s : list)
			{
				if (s.decl.parent.name == type_name) out.add_decl(s.decl, s.source.ast);
			}
		}
	};
}

enum GlobalFilter : char @private
{
	SAME_MODULE,
	VISIBLE,
	PATH_VISIBLE,   // matching `path` and visible
	PATH,           // matching `path`
}

<*
 False for `@private` declarations of other modules and `@local` ones of other files.
 shortcut: `module m @private;` sections are not tracked, their declarations stay offered.
*>
fn bool visible(Context* c, Symbol* s) @private
{
	switch (s.decl.visibility)
	{
		case PRIVATE: return s.mod == c.mod;
		case LOCAL: return s.source.ast == c.ast;
		default: return true;
	}
}

<*
 The top-level non-method declarations whose module passes `filter`.
*>
fn void add_globals(Completion* out, Context* c, GlobalFilter filter, String path = "") @private
{
	String prefix = out.prefix;
	symbols.@each(; String name, List{Symbol} list)
	{
		if (name.starts_with(prefix))
		{
			foreach (s : list)
			{
				if (s.decl.parent.span.len || !visible(c, &s)) continue;
				bool ok;
				switch (filter)
				{
					case SAME_MODULE: ok = s.mod == c.mod;
					case VISIBLE: ok = c.sees(s.mod);
					case PATH_VISIBLE: ok = matches_path(s.mod, path) && c.sees(s.mod);
					case PATH: ok = matches_path(s.mod, path);
				}
				if (ok) out.add_decl(s.decl, s.source.ast);
			}
		}
	};
}

<*
 Calls `@body(mod)` for the module path of every visible indexed source, once per `module` section.
*>
macro void @each_module(; @body(String mod)) @private
{
	foreach (src : sources)
	{
		if (src.hidden) continue;
		foreach (d : src.ast.decls)
		{
			if (d.kind == MODULE) @body(d.name);
		}
	}
}

fn String last_segment(String mod) @private
{
	if (try i = mod.rindex_of("::")) return mod[i + 2..];
	return mod;
}

fn void complete_path(Completion* out, Context* c, String path) @private
{
	// As in find_global: the visible matching modules, else any matching module.
	sz before = out.items.len();
	add_globals(out, c, PATH_VISIBLE, path);
	if (out.items.len() == before) add_globals(out, c, PATH, path);
	String needle = string::tformat("::%s::", path);
	@each_module(; String mod)
	{
		String hay = string::tformat("::%s", mod);
		if (try i = hay.index_of(needle))
		{
			String rest = hay[i + needle.len..];
			if (try j = rest.index_of("::")) rest = rest[:j];
			out.add({ .kind = MODULE, .label = rest, .detail = mod });
		}
	};
}

fn void complete_plain(Completion* out, Context* c) @private
{
	List{syntax::Decl*} list = locals(c);
	for (sz i = list.len(); i > 0; i--) out.add_decl(list[i - 1], c.ast);   // innermost first
	add_globals(out, c, SAME_MODULE);
	add_globals(out, c, VISIBLE);
	foreach (k : syntax::TokenKind::values)
	{
		if (is_keyword(k)) out.add({ .kind = KEYWORD, .label = k.text });
	}
	foreach (imp : c.imports) out.add({ .kind = MODULE, .label = last_segment(imp), .detail = imp });
	@each_module(; String mod)
	{
		if (c.sees(mod)) out.add({ .kind = MODULE, .label = last_segment(mod), .detail = mod });
	};
}
