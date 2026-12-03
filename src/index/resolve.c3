module ccu::index;
import std::collections::list, ccu::syntax;

<*
 The name under the cursor, with its qualifiers as written.
*>
struct Target
{
	String name;
	syntax::Span span;  // of the name token
	syntax::TokenKind kind;
	String path;        // `io` of `io::printn`, or ""
	bool member;        // follows a '.'
	sz dot;             // the token index of that '.'
}

fn bool is_name(syntax::TokenKind k) @inline @private
{
	switch (k)
	{
		case IDENT:
		case CONST_IDENT:
		case TYPE_IDENT:
		case AT_IDENT:
		case AT_CONST_IDENT:
		case AT_TYPE_IDENT:
		case CT_IDENT:
		case CT_CONST_IDENT:
		case CT_TYPE_IDENT:
		case HASH_IDENT:
			return true;
		default:
			return false;
	}
}

<*
 The `a::b::` path written before token `i`, or "".
*>
fn String path_before(syntax::Ast* ast, syntax::Token[] toks, sz i) @private
{
	sz j = i;
	while (j >= 2 && toks[j - 1].kind == SCOPE && toks[j - 2].kind == IDENT) j -= 2;
	if (j == i) return "";
	syntax::Token last = toks[i - 2];
	return ast.src[toks[j].start : last.start + last.len - toks[j].start];
}

<*
 The name token at `offset` (or ending there) and its qualifiers.
 shortcut: works on tokens, not on Expr/TypeRef nodes, so it also works in broken statements.
*>
fn Target? target_at(syntax::Ast* ast, sz offset)
{
	syntax::Token[] toks = ast.lexed.tokens.array_view();
	sz i = -1;
	foreach (j, t : toks)
	{
		if (t.kind == EOF || t.start > offset) break;
		if (offset < (sz)t.start + t.len)
		{
			i = j;
			break;
		}
		if (offset == (sz)t.start + t.len && is_name(t.kind)) i = j;   // the cursor right after a name
	}
	if (i < 0 || !is_name(toks[i].kind)) return NOT_FOUND~;
	// shortcut: a module path segment (`io` of `io::printn`) resolves to nothing yet.
	if (is_path_segment(toks, i)) return NOT_FOUND~;
	return target_of(ast, toks, i);
}

fn bool is_path_segment(syntax::Token[] toks, sz i) @inline @private
	=> toks[i].kind == IDENT && i + 1 < toks.len && toks[i + 1].kind == SCOPE;

<*
 The name token `toks[i]` and its qualifiers.
*>
fn Target target_of(syntax::Ast* ast, syntax::Token[] toks, sz i) @private
{
	syntax::Span span = { toks[i].start, toks[i].len };
	Target t = { .name = ast.text(span), .span = span, .kind = toks[i].kind, .path = path_before(ast, toks, i) };
	if (!t.path.len && i >= 2 && toks[i - 1].kind == DOT)
	{
		t.member = true;
		t.dot = i - 1;
	}
	return t;
}

<*
 A declaration found by name resolution, with the source it is in.
*>
struct Resolved
{
	syntax::Decl* decl;
	syntax::Ast* ast;
	String uri;
}

<*
 Where the cursor is: module, imports and the enclosing function or macro.
*>
struct Context @private
{
	String uri;
	syntax::Ast* ast;
	String mod;
	List{String} imports;
	syntax::Decl* func;
	sz offset;
}

fn bool contains(syntax::Span s, sz offset) @inline @private => offset >= s.start && offset <= s.end();

fn Context context_at(String uri, syntax::Ast* ast, sz offset) @private
{
	Context c = { .uri = uri, .ast = ast, .offset = offset };
	c.imports.tinit();
	foreach (d : ast.decls)
	{
		if (d.kind == MODULE)
		{
			if (d.span.start > offset) break;
			c.mod = d.name;
			c.imports.clear();
			continue;
		}
		if (d.kind == IMPORT) c.imports.push(d.name);
		if ((d.kind == FUNC || d.kind == MACRO) && contains(d.span, offset)) c.func = d;
	}
	return c;
}

<*
 True when a declaration in module `mod` is visible from `c`: the same module, an imported
 module or one below it (imports are recursive), or `std::core`, which is always visible.
*>
fn bool Context.sees(&c, String mod)
{
	if (mod == c.mod || mod == "std::core" || mod.starts_with("std::core::")) return true;
	foreach (imp : c.imports)
	{
		if (mod.starts_with(imp) && (mod.len == imp.len || mod[imp.len..].starts_with("::"))) return true;
	}
	return false;
}

<*
 True when the module path `mod` ends with the written qualifier `path` (`io` matches `std::io`).
*>
fn bool matches_path(String mod, String path) @private
{
	if (!mod.ends_with(path)) return false;
	return mod.len == path.len || mod[:mod.len - path.len].ends_with("::");
}

// --- Locals

fn void add_local(List{syntax::Decl*}* out, syntax::Decl* d, sz offset) @inline @private
{
	if (d && d.name.len && d.name_span.start <= offset) out.push(d);
}

<*
 Declarations made inside conditions: `if (try x = f())`, `if (catch err = g())`, `for (int i = 0; ...)`.
*>
fn void condition_decls(syntax::Expr* e, sz offset, List{syntax::Decl*}* out) @private
{
	if (!e) return;
	switch (e.kind)
	{
		case DECL:
		case TRY:
		case CATCH:
			add_local(out, e.decl, offset);
			condition_decls(e.left, offset, out);
		case LIST:
			foreach (x : e.list) condition_decls(x, offset, out);
		case BINARY:
			condition_decls(e.left, offset, out);
			condition_decls(e.right, offset, out);
		case GROUP:
			condition_decls(e.left, offset, out);
		default:
			break;
	}
}

<*
 Statements in order: declarations before `offset` stay visible to the ones after them.
*>
fn void sequence_locals(syntax::Stmt*[] stmts, sz offset, List{syntax::Decl*}* out) @private
{
	foreach (s : stmts)
	{
		if (s.span.start > offset) break;
		if (s.kind == DECLARE)
		{
			foreach (d : s.decls) add_local(out, d, offset);
			continue;
		}
		stmt_locals(s, offset, out);
	}
}

fn void stmt_locals(syntax::Stmt* s, sz offset, List{syntax::Decl*}* out) @private
{
	if (!s || !contains(s.span, offset)) return;
	foreach (d : s.decls) add_local(out, d, offset);   // foreach variables, `defer (catch err)`
	condition_decls(s.expr, offset, out);
	condition_decls(s.init, offset, out);
	sequence_locals(s.stmts.array_view(), offset, out);
	stmt_locals(s.body, offset, out);
	stmt_locals(s.else_body, offset, out);
}

<*
 The parameters and locals of the enclosing function visible at the cursor, outermost first.
 shortcut: lambdas and statements nested inside expressions are not entered.
*>
fn List{syntax::Decl*} locals(Context* c) @private
{
	List{syntax::Decl*} out;
	out.tinit();
	if (!c.func) return out;
	foreach (p : c.func.params) add_local(&out, p, c.offset);
	stmt_locals(c.func.body, c.offset, &out);
	return out;
}

fn syntax::Decl* find_local(Context* c, String name) @private
{
	List{syntax::Decl*} list = locals(c);
	for (sz i = list.len(); i > 0; i--)
	{
		if (list[i - 1].name == name) return list[i - 1];
	}
	return null;
}

// --- Globals

<*
 Top-level non-method declarations named `name`: qualified ones by module-path suffix
 (preferring visible modules), unqualified ones from the same module, else from visible modules.
*>
fn void find_global(Context* c, String name, String path, List{Resolved}* out) @private
{
	Symbol[] syms = symbols_named(name);
	sz first = out.len();
	for (int pass = 0; pass < 2 && out.len() == first; pass++)
	{
		foreach (s : syms)
		{
			if (s.decl.parent.span.len) continue;
			bool ok;
			if (path.len)
			{
				ok = matches_path(s.mod, path) && (pass == 1 || c.sees(s.mod));
			}
			else
			{
				ok = pass == 0 ? s.mod == c.mod : c.sees(s.mod);
			}
			if (ok) out.push({ s.decl, s.source.ast, s.source.uri });
		}
	}
}

<*
 `recv.name`: the member, enum value or method `name` of the receiver's inferred type (REQ-CORE-006).
*>
fn void find_member(Context* c, Target* t, List{Resolved}* out) @private
{
	foreach (m : members_before(c, t.dot, t.name, false)) out.push(m.r);
}

<*
 The declarations the name at `offset` refers to: locals and parameters of the enclosing
 function, then the same module, then imported modules; `Type.name` and `var.name` best-effort.
 Temp allocations: call inside @pool.
*>
fn List{Resolved} resolve(String uri, syntax::Ast* ast, sz offset)
{
	Target? t = target_at(ast, offset);
	if (catch t)
	{
		List{Resolved} out;
		out.tinit();
		return out;
	}
	return resolve_target(uri, ast, &t);
}

<*
 The declarations the name `t` refers to; see `resolve`. Temp allocations: call inside @pool.
*>
fn List{Resolved} resolve_target(String uri, syntax::Ast* ast, Target* t) @private
{
	List{Resolved} out;
	out.tinit();
	Context c = context_at(uri, ast, t.span.start);
	if (t.member)
	{
		find_member(&c, t, &out);
		return out;
	}
	if (!t.path.len)
	{
		syntax::Decl* local = find_local(&c, t.name);
		if (local)
		{
			out.push({ local, ast, uri });
			return out;
		}
	}
	find_global(&c, t.name, t.path, &out);
	return out;
}
