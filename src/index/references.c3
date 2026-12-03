module ccu::index;
import std::collections::list, ccu::syntax;

<*
 A name in a source: a reference or the declaration's own name.
*>
struct Location
{
	String uri;
	syntax::Ast* ast;
	syntax::Span span;
}

<*
 True for parameters and the locals of a function body: they cannot be named from another source.
*>
fn bool is_local(Resolved r) @private
{
	if (r.decl.kind == PARAM || r.decl.kind == BODY_PARAM) return true;
	if (r.decl.kind != VAR && r.decl.kind != CONST) return false;
	foreach (d : r.ast.decls) if (d == r.decl) return false;
	return true;
}

<*
 The references to the declaration named at `offset`, found by resolving every name token with
 the same spelling in the visible indexed sources (only the declaring source for locals).
 `include_decl` adds the declaration's own name first. Temp allocations: call inside @pool.
*>
fn List{Location} references(String uri, syntax::Ast* ast, sz offset, bool include_decl)
{
	List{Location} out;
	out.tinit();
	List{Resolved} found = resolve(uri, ast, offset);
	if (!found.len()) return out;
	Resolved target = found[0];
	if (include_decl) out.push({ target.uri, target.ast, target.decl.name_span });
	bool local = is_local(target);
	foreach (src : sources)
	{
		if (src.hidden || (local && src.ast != target.ast)) continue;
		foreach (t : src.ast.lexed.tokens)
		{
			if (!is_name(t.kind) || src.ast.text({ t.start, t.len }) != target.decl.name) continue;
			if (src.ast == target.ast && t.start == target.decl.name_span.start) continue;
			foreach (r : resolve(src.uri, src.ast, t.start))
			{
				if (r.decl != target.decl) continue;
				out.push({ src.uri, src.ast, { t.start, t.len } });
				break;
			}
		}
	}
	return out;
}

<*
 The name at `offset` when it can be renamed: it resolves to a declaration. Temp allocations: call inside @pool.
*>
fn syntax::Span? rename_span(String uri, syntax::Ast* ast, sz offset)
{
	Target t = target_at(ast, offset)!;
	if (!resolve(uri, ast, offset).len()) return NOT_FOUND~;
	return t.span;
}

<*
 The names to replace to rename the declaration at `offset` to `new_name`, the declaration first.
 Fails when nothing resolves there or `new_name` is not a single name of the same kind
 (`foo` stays a lowercase name, `Foo` a type name, `FOO` a constant, `@foo` a macro name).
 Temp allocations: call inside @pool.
*>
fn List{Location}? rename_locations(String uri, syntax::Ast* ast, sz offset, String new_name)
{
	Target t = target_at(ast, offset)!;
	syntax::Lexed lexed = syntax::lex(tmem, new_name);
	syntax::Token[] toks = lexed.tokens.array_view();
	if (lexed.errors.len() || toks.len != 2 || toks[0].kind != t.kind || toks[0].len != new_name.len) return NOT_FOUND~;
	List{Location} out = references(uri, ast, offset, true);
	if (!out.len()) return NOT_FOUND~;
	return out;
}
