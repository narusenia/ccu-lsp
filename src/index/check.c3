module ccu::index;
import std::collections::list, std::collections::set, ccu::syntax;

// Own diagnostics for unresolved symbols (REQ-PROJ-005). Only certain cases are reported:
// a lowercase name declared nowhere (not in the index, not in the enclosing function), and a
// member that a struct, union or bitstruct without inline members does not have.

<*
 An own diagnostic: a name that resolves to nothing.
*>
struct Unresolved
{
	syntax::Span span;
	String message;
}

<*
 The unresolved names in the function bodies of an open document. Nothing is reported
 when the file has syntax errors, when the standard library is not indexed, or when one of its
 imports names no indexed module: the index cannot be complete then.
 Temp allocations: call inside @pool.
*>
fn List{Unresolved} unresolved(String uri, syntax::Ast* ast)
{
	List{Unresolved} out;
	out.tinit();
	if (ast.errors.len() || !module_indexed("std::core")) return out;
	foreach (d : ast.decls)
	{
		if (d.kind == IMPORT && !module_indexed(d.name)) return out;
	}
	Checker ch = { .uri = uri, .ast = ast, .out = &out };
	foreach (d : ast.decls)
	{
		// Macro bodies are skipped: c3c checks them only where they are expanded.
		if (d.kind != FUNC || !d.body) continue;
		ch.names = {};
		ch.names.tinit();
		foreach (m : ast.decls)
		{
			if (m.span.start > d.span.start) break;
			if (m.kind == MODULE) foreach (g : m.generics) ch.names.add(g);
		}
		foreach (g : d.generics) ch.names.add(g);
		ch.collect_decl(d);
		// Two passes: collect every name declared in the body, then check against them.
		ch.report = false;
		ch.stmt(d.body);
		ch.report = true;
		ch.stmt(d.body);
	}
	return out;
}

<*
 True when some indexed source declares module `mod` or a module below it (`std::core::mem`).
*>
fn bool module_indexed(String mod) @private
{
	foreach (src : sources)
	{
		if (src.hidden) continue;
		foreach (d : src.ast.decls)
		{
			if (d.kind != MODULE) continue;
			if (d.name == mod || (d.name.starts_with(mod) && d.name[mod.len..].starts_with("::"))) return true;
		}
	}
	return false;
}

struct Checker @private
{
	String uri;
	syntax::Ast* ast;
	List{Unresolved}* out;
	HashSet{String} names;   // every name declared in the function, ignoring scopes
	bool report;             // false in the collecting pass
}

<*
 Adds the names of `d`, its parameters and members to the function's names.
*>
fn void Checker.collect_decl(&self, syntax::Decl* d)
{
	if (!d) return;
	if (d.name.len) self.names.add(d.name);
	foreach (p : d.params) self.collect_decl(p);
	foreach (c : d.children) self.collect_decl(c);
	foreach (g : d.generics) self.names.add(g);
}

fn void Checker.stmt(&self, syntax::Stmt* s)
{
	if (!s) return;
	foreach (d : s.decls)
	{
		self.collect_decl(d);
		self.expr(d.init);
	}
	self.expr(s.expr);
	self.expr(s.init);
	self.expr(s.incr);
	foreach (a : s.args) self.expr(a);
	foreach (child : s.stmts) self.stmt(child);
	self.stmt(s.body);
	self.stmt(s.else_body);
}

fn bool is_checked_name(String name) @inline @private => name.len && name[0] >= 'a' && name[0] <= 'z';

fn void Checker.expr(&self, syntax::Expr* e)
{
	if (!e) return;
	switch (e.kind)
	{
		case IDENT:
			if (!self.report || !is_checked_name(e.name) || self.names.contains(e.name) || symbols_named(e.name).len) return;
			self.out.push({ { e.span.end() - (uint)e.name.len, (uint)e.name.len }, string::tformat("'%s' could not be found, did you spell it right?", e.name) });
			return;
		case CT_CALL:
		case TYPE:
		case TYPE_PROPERTY:
			return;   // compile-time arguments may name anything
		case ACCESS:
			self.expr(e.left);
			if (self.report && e.left && e.right && e.right.kind == IDENT) self.member(e);
			return;
		case LAMBDA:
		case DECL:
			self.collect_decl(e.decl);
			if (e.decl) self.expr(e.decl.init);
			if (e.decl) self.stmt(e.decl.body);
		case CALL:
			self.collect_decl(e.decl);   // trailing body parameters
		case TRY:
		case CATCH:
			self.collect_decl(e.decl);
			if (e.decl) self.expr(e.decl.init);
		default:
			break;
	}
	self.expr(e.left);
	self.expr(e.right);
	self.expr(e.third);
	foreach (x : e.list) self.expr(x);
	self.stmt(e.body);
}

<*
 `recv.name`: reported when `recv` is a value whose type is a struct, union or bitstruct
 that has no member or method `name` and no inline member.
*>
fn void Checker.member(&self, syntax::Expr* e)
{
	Context* c = ctx_of(self.uri, self.ast, e.span.start);
	ambiguous = false;
	Val? v = expr_val(e.left, c, 0);
	if (catch v) return;
	if (v.kind != VALUE || !v.ty) return;
	foreach (ch : v.ty.suffix) if (ch != '*') return;
	Binding[] bindings;
	Resolved r = type_decl(v.ty, &bindings);
	if (!r.decl) return;
	switch (r.decl.kind)
	{
		case STRUCT:
		case UNION:
		case BITSTRUCT:
			break;
		default:
			return;
	}
	if (has_inline_member(r.decl)) return;
	List{Member} found;
	found.tinit();
	val_members(v, e.right.name, false, &found);
	if (found.len() || ambiguous) return;
	String type_name = r.decl.name.len ? r.decl.name : "the type";
	self.out.push({ { e.right.span.start, e.right.span.len }, string::tformat("There is no field or method '%s.%s'.", type_name, e.right.name) });
}

fn bool has_inline_member(syntax::Decl* d) @private
{
	foreach (c : d.children)
	{
		if (c.is_inline) return true;
		if (!c.name.len && has_inline_member(c)) return true;
	}
	return false;
}
