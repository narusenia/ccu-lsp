module ccu::index;
import std::collections::list, ccu::syntax;

// Inlay hints (REQ-FEAT-003): inferred types of untyped variables and parameter names of arguments.

enum HintKind : char
{
	TYPE,
	PARAMETER,
}

struct Hint
{
	HintKind kind;
	sz offset;      // where the label goes
	String label;   // `: List{int}` or `count:`
}

<*
 The hints inside the byte range [start, end) of the function and macro bodies of `ast`.
 Temp allocations: call inside @pool.
*>
fn List{Hint} inlay_hints(String uri, syntax::Ast* ast, sz start, sz end)
{
	List{Hint} out;
	out.tinit();
	Hinter h = { .uri = uri, .ast = ast, .start = start, .end = end, .out = &out };
	foreach (d : ast.decls)
	{
		if ((d.kind != FUNC && d.kind != MACRO) || !d.body) continue;
		if (d.span.end() < start || d.span.start >= end) continue;
		h.stmt(d.body);
	}
	return out;
}

struct Hinter @private
{
	String uri;
	syntax::Ast* ast;
	sz start;
	sz end;
	List{Hint}* out;
}

fn void Hinter.add(&self, HintKind kind, sz offset, String label)
{
	if (offset < self.start || offset >= self.end) return;
	self.out.push({ kind, offset, label });
}

<*
 The type of `t` as it would be written: `std::io::File*`, `List{int}`.
*>
fn String ty_text(Ty* t) @private
{
	DString s;
	s.tinit();
	if (t.nested.decl)
	{
		s.append(t.nested.decl.name);
	}
	else
	{
		if (t.path.len) s.appendf("%s::", t.path);
		s.append(t.name);
	}
	if (t.args.len)
	{
		s.append("{");
		foreach (i, a : t.args)
		{
			if (i) s.append(", ");
			s.append(ty_text(a));
		}
		s.append("}");
	}
	s.append(t.suffix);
	return s.str_view();
}

<*
 `: Type` after an untyped variable whose type is inferred.
*>
fn void Hinter.decl_type(&self, syntax::Decl* d)
{
	if (!d || d.type.span.len || !d.name.len) return;
	if (d.name_span.end() < self.start || d.name_span.end() >= self.end) return;
	Context* c = ctx_of(self.uri, self.ast, d.name_span.end());
	Val? v = decl_val(d, self.ast, c, 0);
	if (catch v) return;
	if (v.kind != VALUE || !v.ty || !v.ty.name.len && !v.ty.nested.decl) return;
	self.add(TYPE, d.name_span.end(), string::tformat(": %s", ty_text(v.ty)));
}

fn void Hinter.stmt(&self, syntax::Stmt* s)
{
	if (!s || s.span.end() < self.start || s.span.start >= self.end) return;
	if (s.kind == DECLARE || s.kind == FOREACH)
	{
		foreach (d : s.decls) self.decl_type(d);
	}
	foreach (d : s.decls) self.expr(d.init);
	self.expr(s.expr);
	self.expr(s.init);
	self.expr(s.incr);
	foreach (a : s.args) self.expr(a);
	foreach (child : s.stmts) self.stmt(child);
	self.stmt(s.body);
	self.stmt(s.else_body);
}

fn void Hinter.expr(&self, syntax::Expr* e)
{
	if (!e || e.span.end() < self.start || e.span.start >= self.end) return;
	switch (e.kind)
	{
		case CT_CALL:
		case TYPE:
			return;
		case CALL:
			self.params(e);
		case LAMBDA:
			if (e.decl) self.stmt(e.decl.body);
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
 `name:` before each positional argument of a call whose callee resolves, unless the argument
 is a name equal to the parameter's. A method called on a value skips `self`.
*>
fn void Hinter.params(&self, syntax::Expr* call)
{
	if (!call.list.len()) return;
	Context* c = ctx_of(self.uri, self.ast, call.span.start);
	Val? f = expr_val(call.left, c, 0);
	if (catch f) return;
	if (f.kind != FUNC) return;
	syntax::Decl* d = f.func.decl;
	sz skip;
	if (d.parent.span.len && call.left.kind == ACCESS)
	{
		if (try recv = expr_val(call.left.left, c, 0)) if (recv.kind == VALUE) skip = 1;
	}
	foreach (i, arg : call.list)
	{
		if (arg.kind == NAMED_ARG) return;   // the rest are named as well
		sz p = i + skip;
		if (p >= d.params.len()) return;
		syntax::Decl* param = d.params[p];
		if (param.is_vararg) return;
		if (!param.name.len || param.name[0] == '$' || param.name[0] == '#') continue;
		if (arg.kind == IDENT && !arg.path.len && arg.name == param.name) continue;
		self.add(PARAMETER, arg.span.start, string::tformat("%s:", param.name));
	}
}
