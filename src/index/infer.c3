module ccu::index;
import std::collections::list, ccu::syntax;

// Type inference for member access (REQ-CORE-006). Everything is temp allocated: call inside @pool.

const int MAX_DEPTH @private = 24;   // bounds recursion through aliases, initializers and receivers

bool ambiguous @private;   // set when a type or name had several declarations (`$if` branches); the checker resets it

<*
 A type as written: a base name resolved in `ctx`, its generic arguments and the suffix after them.
*>
struct Ty @private
{
	String path;            // `io` of `io::File`, or ""
	String name;            // "" for `$typeof(...)` and for a nested type (`nested` set)
	Ty*[] args;             // generic arguments: `int` of `List{int}`
	String suffix;          // `*`, `[]`, `[4]*` ...; the optional `?` is dropped
	Context* ctx;           // where `path` and `name` are looked up
	Resolved nested;        // a struct or union declared inside another type, with no name of its own
}

<*
 A generic parameter (`Type` of `module std::collections::list <Type>;`) bound to an argument.
*>
struct Binding @private
{
	String name;
	Ty* ty;
}

enum ValKind : char @private
{
	VALUE,   // a value of type `ty`
	TYPE,    // the type `ty` itself: `Foo` in `Foo.bar`
	FUNC,    // a function, macro or method: `func`, with the receiver's bindings
}

struct Val @private
{
	ValKind kind;
	Ty* ty;
	Resolved func;
	Binding[] bindings;
}

<*
 A member found on a type: a field, enum value, interface method or method.
*>
struct Member @private
{
	Resolved r;
	Binding[] bindings;   // of the type it was found on
	Ty* owner;            // the type it was found on
}

fn Context* ctx_of(String uri, syntax::Ast* ast, sz offset) @private
{
	Context* c = mem::tnew(Context);
	*c = context_at(uri, ast, offset);
	return c;
}

fn Context* ctx_of_resolved(Resolved r) @inline @private => ctx_of(r.uri, r.ast, r.decl.span.start);

fn bool is_ident_char(char c) @inline @private => c.is_alnum() || c == '_' || c == '$';

<*
 The index of the bracket closing the one at `open`, or `s.len`.
*>
fn sz closing(String s, sz open) @private
{
	int depth;
	for (sz i = open; i < s.len; i++)
	{
		switch (s[i])
		{
			case '(':
			case '[':
			case '{':
				depth++;
			case ')':
			case ']':
			case '}':
				if (--depth == 0) return i;
			default:
				break;
		}
	}
	return s.len;
}

<*
 Parses the text of a type (`std::io::File*`, `List{Foo*}[]`, `int?`) in `ctx`, substituting
 the generic parameters in `bindings`. Unparsable text gives a type without a name.
 shortcut: whitespace inside a type is only skipped between its parts, enough for written code.
*>
fn Ty* ty_from_text(String text, Context* ctx, Binding[] bindings, int depth = 0) @private
{
	Ty* t = mem::tnew(Ty, { .ctx = ctx });
	String s = text.trim();
	sz i;
	sz name_start;
	while (true)
	{
		name_start = i;
		while (i < s.len && is_ident_char(s[i])) i++;
		if (i + 1 < s.len && s[i] == ':' && s[i + 1] == ':' && i > name_start)
		{
			i += 2;
			continue;
		}
		break;
	}
	t.name = s[name_start:i - name_start];
	if (name_start) t.path = s[:name_start - 2];
	String rest = s[i..].trim();
	if (rest.len && rest[0] == '{' && depth < MAX_DEPTH)
	{
		sz close = closing(rest, 0);
		String inner = rest[1:close > 0 ? close - 1 : 0];
		List{Ty*} args;
		args.tinit();
		sz start;
		int nest;
		for (sz j = 0; j <= inner.len; j++)
		{
			if (j < inner.len)
			{
				char c = inner[j];
				if (c == '(' || c == '[' || c == '{') nest++;
				if (c == ')' || c == ']' || c == '}') nest--;
				if (c != ',' || nest) continue;
			}
			String arg = inner[start:j - start].trim();
			if (arg.len) args.push(ty_from_text(arg, ctx, bindings, depth + 1));
			start = j + 1;
		}
		t.args = args.array_view();
		rest = close < rest.len ? rest[close + 1..].trim() : "";
	}
	t.suffix = rest.ends_with("?") ? rest[:rest.len - 1] : rest;
	if (!t.path.len)
	{
		foreach (b : bindings)
		{
			if (b.name != t.name) continue;
			Ty* sub = mem::tnew(Ty);
			*sub = *b.ty;
			sub.suffix = b.ty.suffix.tconcat(t.suffix);
			return sub;
		}
	}
	return t;
}

fn Ty* ty_of_ref(syntax::TypeRef ref, syntax::Ast* ast, Context* ctx, Binding[] bindings) @private
{
	if (!ref.span.len) return null;
	return ty_from_text(ast.text(ref.span), ctx, bindings);
}

fn Ty* with_suffix(Ty* t, String suffix) @private
{
	Ty* out = mem::tnew(Ty);
	*out = *t;
	out.suffix = suffix;
	return out;
}

<*
 The generic parameter names of `d`: its own (`struct Atomic <Type>`) or its module's.
*>
fn String[] generic_names(syntax::Decl* d, syntax::Ast* ast) @private
{
	if (d.generics.len()) return d.generics.array_view();
	String[] names;
	foreach (m : ast.decls)
	{
		if (m.span.start > d.span.start) break;
		if (m.kind == MODULE) names = m.generics.array_view();
	}
	return names;
}

<*
 The declaration a type name refers to, following `alias`es, with the bindings of its generic
 parameters. Builtin and unknown types give a null decl.
*>
fn Resolved type_decl(Ty* t, Binding[]* bindings, int depth = 0) @private
{
	*bindings = {};
	if (t.nested.decl) return t.nested;
	if (!t.name.len || depth > MAX_DEPTH) return {};
	List{Resolved} found;
	found.tinit();
	find_global(t.ctx, t.name, t.path, &found);
	if (found.len() > 1) ambiguous = true;
	foreach (r : found)
	{
		switch (r.decl.kind)
		{
			case ALIAS:
				if (r.decl.params.len() || !r.decl.type.span.len) continue;   // `alias Cb = fn ...`, `alias f = g`
				Context* ctx = ctx_of_resolved(r);
				Ty* target = ty_of_ref(r.decl.type, r.ast, ctx, {});
				if (target.suffix.len) return {};   // an alias of a pointer or array type
				return type_decl(target, bindings, depth + 1);
			case STRUCT:
			case UNION:
			case BITSTRUCT:
			case ENUM:
			case FAULT:
			case CONSTSET:
			case INTERFACE:
			case TYPEDEF:
				String[] names = generic_names(r.decl, r.ast);
				sz n = min(names.len, t.args.len);
				if (n)
				{
					Binding[] b = mem::talloc_array(Binding, n);
					for (sz i = 0; i < n; i++) b[i] = { names[i], t.args[i] };
					*bindings = b;
				}
				return r;
			default:
				continue;
		}
	}
	return {};
}

<*
 True when `s` has a member `name` (or one starting with `name` when `prefix` is set).
*>
fn bool name_matches(String s, String name, bool prefix) @inline @private
{
	return prefix ? s.starts_with(name) : s == name;
}

fn void add_child_members(List{Member}* out, Resolved type, Binding[] bindings, Ty* owner, String name, bool prefix) @private
{
	foreach (child : type.decl.children)
	{
		if (!child.name.len)
		{
			add_child_members(out, { child, type.ast, type.uri }, bindings, owner, name, prefix);
		}
		else if (name_matches(child.name, name, prefix))
		{
			out.push({ { child, type.ast, type.uri }, bindings, owner });
		}
	}
}

<*
 True when `d` is a method of type `type_name`: declared on the type or on a plain alias of it
 (`alias LinkedHashMap = OrderedMap;` then `fn LinkedHashMap.init`).
*>
fn bool owns(String type_name, syntax::Decl* d) @private
{
	if (!d.parent.span.len) return false;
	if (d.parent.name == type_name) return true;
	foreach (s : symbols_named(d.parent.name))
	{
		syntax::Decl* a = s.decl;
		if (a.kind == ALIAS && !a.params.len() && a.value.len && a.type.name == type_name) return true;
	}
	return false;
}

fn void add_methods(List{Member}* out, String type_name, Binding[] bindings, Ty* owner, String name, bool prefix) @private
{
	if (!prefix)
	{
		foreach (s : symbols_named(name))
		{
			if (owns(type_name, s.decl)) out.push({ { s.decl, s.source.ast, s.source.uri }, bindings, owner });
		}
		return;
	}
	symbols.@each(; String key, List{Symbol} list)
	{
		if (key.starts_with(name))
		{
			foreach (s : list)
			{
				if (owns(type_name, s.decl)) out.push({ { s.decl, s.source.ast, s.source.uri }, bindings, owner });
			}
		}
	};
}

<*
 The members of type `t`: fields, enum values and interface methods, then methods. A `typedef`
 has its own methods, the fields of its base type and, when `inline`, the base type's methods.
 `any` has the methods of every visible interface.
*>
fn void type_members(Ty* t, String name, bool prefix, List{Member}* out, bool methods = true, int depth = 0) @private
{
	if (depth > MAX_DEPTH) return;
	if (!t.path.len && t.name == "any")
	{
		symbols.@each(; String key, List{Symbol} list)
		{
			foreach (s : list)
			{
				if (s.decl.kind != INTERFACE || !t.ctx.sees(s.mod)) continue;
				add_child_members(out, { s.decl, s.source.ast, s.source.uri }, {}, t, name, prefix);
			}
		};
		return;
	}
	Binding[] bindings;
	Resolved r = type_decl(t, &bindings);
	if (!r.decl) return;
	if (r.decl.kind == TYPEDEF)
	{
		if (methods) add_methods(out, r.decl.name, bindings, t, name, prefix);
		Ty* base = ty_of_ref(r.decl.type, r.ast, ctx_of_resolved(r), bindings);
		if (base && !base.suffix.len) type_members(base, name, prefix, out, methods && r.decl.is_inline, depth + 1);
		return;
	}
	add_child_members(out, r, bindings, t, name, prefix);
	if (methods && r.decl.name.len && !t.nested.decl) add_methods(out, r.decl.name, bindings, t, name, prefix);
}

<*
 The members reachable with `.` from `v`: pointers are dereferenced, arrays have none here.
*>
fn void val_members(Val v, String name, bool prefix, List{Member}* out) @private
{
	if (!v.ty) return;
	switch (v.kind)
	{
		case VALUE:
			foreach (c : v.ty.suffix) if (c != '*') return;
			type_members(v.ty, name, prefix, out);
		case TYPE:
			if (!v.ty.suffix.len) type_members(v.ty, name, prefix, out);
		case FUNC:
			return;
	}
}

fn Val? member_val(Val v, String name) @private
{
	List{Member} found;
	found.tinit();
	val_members(v, name, false, &found);
	if (!found.len()) return NOT_FOUND~;
	Member m = found[0];
	syntax::Decl* d = m.r.decl;
	switch (d.kind)
	{
		case FUNC:
		case MACRO:
			return { .kind = FUNC, .func = m.r, .bindings = m.bindings };
		case ENUM_VALUE:
			return { .kind = VALUE, .ty = with_suffix(m.owner, "") };
		case STRUCT:
		case UNION:
		case BITSTRUCT:
			return { .kind = VALUE, .ty = mem::tnew(Ty, { .nested = m.r, .ctx = m.owner.ctx }) };
		default:
			Ty* t = ty_of_ref(d.type, m.r.ast, ctx_of_resolved(m.r), m.bindings);
			if (!t) return NOT_FOUND~;
			return { .kind = VALUE, .ty = t };
	}
}

fn Val? call_val(Val v) @private
{
	if (v.kind != FUNC) return NOT_FOUND~;
	Ty* t = ty_of_ref(v.func.decl.type, v.func.ast, ctx_of_resolved(v.func), v.bindings);
	if (!t) return NOT_FOUND~;
	return { .kind = VALUE, .ty = t };
}

<*
 `v[i]`: the element of an array, slice or pointer, or the result of the `@operator([])`
 method of the value's type (`List.@item_at`).
*>
fn Val? index_val(Val v) @private
{
	if (v.kind != VALUE) return NOT_FOUND~;
	String s = v.ty.suffix;
	if (s.ends_with("*")) return { .kind = VALUE, .ty = with_suffix(v.ty, s[:s.len - 1]) };
	if (!s.len) return operator_index_val(v);
	if (!s.ends_with("]")) return NOT_FOUND~;
	sz open = s.rindex_of_char('[') ?? 0;
	return { .kind = VALUE, .ty = with_suffix(v.ty, s[:open]) };
}

fn Val? operator_index_val(Val v) @private
{
	List{Member} found;
	found.tinit();
	type_members(v.ty, "", true, &found);
	foreach (m : found)
	{
		if (m.r.decl.kind != FUNC && m.r.decl.kind != MACRO) continue;
		foreach (a : m.r.decl.attrs)
		{
			if (a.name == "@operator" && m.r.ast.text(a.args).trim() == "([])") return call_val({ .kind = FUNC, .func = m.r, .bindings = m.bindings });
		}
	}
	return NOT_FOUND~;
}

<*
 The value of `foreach` variable `d` without a written type: the element of the collection,
 a pointer to it for `&d`. The index variable of `foreach (i, x : ...)` is not inferred.
*>
fn Val? foreach_val(syntax::Decl* d, Context* ctx, int depth) @private
{
	if (!ctx.func) return NOT_FOUND~;
	syntax::Stmt* s = foreach_of(ctx.func.body, d);
	if (!s || s.decls[^1] != d) return NOT_FOUND~;
	Val elem = index_val(expr_val(s.expr, ctx, depth + 1)!)!;
	if (d.is_ref && elem.kind == VALUE) elem.ty = with_suffix(elem.ty, elem.ty.suffix.tconcat("*"));
	return elem;
}

<*
 The `foreach` statement under `s` that declares `d`, or null.
*>
fn syntax::Stmt* foreach_of(syntax::Stmt* s, syntax::Decl* d) @private
{
	if (!s) return null;
	if (s.kind == FOREACH)
	{
		foreach (x : s.decls) if (x == d) return s;
	}
	foreach (child : s.stmts)
	{
		syntax::Stmt* found = foreach_of(child, d);
		if (found) return found;
	}
	syntax::Stmt* found = foreach_of(s.body, d);
	return found ? found : foreach_of(s.else_body, d);
}

fn bool is_type_name(String name) @private
{
	if (!name.len) return false;
	char c = name[0] == '$' && name.len > 1 ? name[1] : name[0];
	if (!c.is_upper()) return false;
	foreach (x : name) if (x.is_lower()) return true;
	return false;
}

<*
 The value of a variable, parameter or constant `d`, declared in `ctx`.
*>
fn Val? decl_val(syntax::Decl* d, syntax::Ast* ast, Context* ctx, int depth) @private
{
	if (d.type.span.len) return { .kind = VALUE, .ty = ty_of_ref(d.type, ast, ctx, {}) };
	if (d.name == "self" && ctx.func && ctx.func.parent.span.len)
	{
		Ty* t = ty_of_ref(ctx.func.parent, ast, ctx, {});
		return { .kind = VALUE, .ty = with_suffix(t, d.is_ref ? "*" : "") };
	}
	if (d.init) return expr_val(d.init, ctx, depth + 1);
	return foreach_val(d, ctx, depth);
}

<*
 The value or type named `path::name` at `c`.
*>
fn Val? name_val(Context* c, String path, String name, int depth) @private
{
	if (depth > MAX_DEPTH) return NOT_FOUND~;
	if (is_type_name(name))
	{
		return { .kind = TYPE, .ty = mem::tnew(Ty, { .path = path, .name = name, .ctx = c }) };
	}
	if (!path.len)
	{
		syntax::Decl* local = find_local(c, name);
		if (local) return decl_val(local, c.ast, c, depth);
	}
	List{Resolved} found;
	found.tinit();
	find_global(c, name, path, &found);
	if (found.len() > 1) ambiguous = true;
	foreach (r : found)
	{
		switch (r.decl.kind)
		{
			case FUNC:
			case MACRO:
				return { .kind = FUNC, .func = r };
			case VAR:
			case CONST:
				return decl_val(r.decl, r.ast, ctx_of_resolved(r), depth);
			default:
				continue;
		}
	}
	return NOT_FOUND~;
}

<*
 The value of expression `e`, written in the source of `c`.
*>
fn Val? expr_val(syntax::Expr* e, Context* c, int depth) @private
{
	if (!e || depth > MAX_DEPTH) return NOT_FOUND~;
	switch (e.kind)
	{
		case IDENT:
			return name_val(c, e.path, e.name, depth + 1);
		case LITERAL:
			if (e.op != STRING) return NOT_FOUND~;
			return { .kind = VALUE, .ty = mem::tnew(Ty, { .name = "String", .ctx = c }) };
		case TYPE:
		case GENERIC:
			return { .kind = TYPE, .ty = ty_from_text(c.ast.text(e.span), c, {}) };
		case CAST:
			if (!e.type) return NOT_FOUND~;
			return { .kind = VALUE, .ty = ty_of_ref(*e.type, c.ast, c, {}) };
		case INITIALIZER:
			if (!e.type) return NOT_FOUND~;
			return { .kind = VALUE, .ty = ty_of_ref(*e.type, c.ast, c, {}) };
		case GROUP:
			return expr_val(e.left, c, depth + 1);
		case CALL:
			return call_val(expr_val(e.left, c, depth + 1)!);
		case ACCESS:
			if (!e.right || e.right.kind != IDENT) return NOT_FOUND~;
			return member_val(expr_val(e.left, c, depth + 1)!, e.right.name);
		case SUBSCRIPT:
			Val v = expr_val(e.left, c, depth + 1)!;
			if (e.right && e.right.kind == RANGE) return v;
			return index_val(v);
		case UNARY:
			Val v = expr_val(e.left, c, depth + 1)!;
			if (e.op == STAR) return index_val(v);
			if (e.op == AMP && v.kind == VALUE) return { .kind = VALUE, .ty = with_suffix(v.ty, v.ty.suffix.tconcat("*")) };
			return NOT_FOUND~;
		case POST_UNARY:
			if (e.op != BANG && e.op != BANGBANG) return NOT_FOUND~;
			return expr_val(e.left, c, depth + 1);
		case BINARY:
			if (e.op != QUESTQUEST) return NOT_FOUND~;
			return expr_val(e.left, c, depth + 1);
		default:
			return NOT_FOUND~;
	}
}

<*
 The value of the expression ending just before token `end`, read backwards from the tokens so
 that it works while the statement does not parse: names, `a.b`, calls, subscripts, groups,
 `f()!`, string literals.
*>
fn Val? tokens_val(Context* c, syntax::Token[] toks, sz end, int depth = 0) @private
{
	if (end <= 0 || depth > MAX_DEPTH) return NOT_FOUND~;
	syntax::Token t = toks[end - 1];
	switch (t.kind)
	{
		case RPAREN:
		case RBRACKET:
			sz open = matching_open(toks, end - 1);
			if (open < 0) return NOT_FOUND~;
			if (t.kind == RBRACKET) return index_val(tokens_val(c, toks, open, depth + 1)!);
			if (open > 0 && ends_operand(toks[open - 1].kind)) return call_val(tokens_val(c, toks, open, depth + 1)!);
			return tokens_val(c, toks, end - 1, depth + 1);   // `(expr)`
		case BANG:
		case BANGBANG:
			return tokens_val(c, toks, end - 1, depth + 1);
		case STRING:
			return { .kind = VALUE, .ty = mem::tnew(Ty, { .name = "String", .ctx = c }) };
		case IDENT:
		case CONST_IDENT:
		case TYPE_IDENT:
		case AT_IDENT:
			String name = c.ast.text({ t.start, t.len });
			if (end >= 2 && toks[end - 2].kind == DOT)
			{
				return member_val(tokens_val(c, toks, end - 2, depth + 1)!, name);
			}
			return name_val(c, path_before(c.ast, toks, end - 1), name, depth + 1);
		default:
			if (syntax::is_type_keyword(t.kind)) return { .kind = TYPE, .ty = mem::tnew(Ty, { .name = c.ast.text({ t.start, t.len }), .ctx = c }) };
			return NOT_FOUND~;
	}
}

fn bool ends_operand(syntax::TokenKind k) @inline @private
{
	switch (k)
	{
		case IDENT:
		case CONST_IDENT:
		case TYPE_IDENT:
		case AT_IDENT:
		case RPAREN:
		case RBRACKET:
		case BANG:
		case BANGBANG:
			return true;
		default:
			return false;
	}
}

<*
 The index of the `(` or `[` matching the closing token at `close`, or -1.
*>
fn sz matching_open(syntax::Token[] toks, sz close) @private
{
	int depth;
	for (sz i = close; i >= 0; i--)
	{
		switch (toks[i].kind)
		{
			case RPAREN:
			case RBRACKET:
				depth++;
			case LPAREN:
			case LBRACKET:
				if (--depth == 0) return i;
			case EOS:
			case LBRACE:
			case RBRACE:
				return -1;
			default:
				break;
		}
	}
	return -1;
}

<*
 The members (starting with `prefix`, or named `prefix` when `exact`) of the receiver ending
 before the `.` at token `dot`.
*>
fn List{Member} members_before(Context* c, sz dot, String name, bool prefix) @private
{
	List{Member} out;
	out.tinit();
	syntax::Token[] toks = c.ast.lexed.tokens.array_view();
	if (try v = tokens_val(c, toks, dot)) val_members(v, name, prefix, &out);
	return out;
}

// --- Initializers

<*
 The index of the unclosed `{` around token `i`, or -1 when the innermost unclosed bracket is
 not a brace or, unless `statements` is set, a `;` comes first.
*>
fn sz enclosing_brace(syntax::Token[] toks, sz i, bool statements = false) @private
{
	int depth;
	for (sz j = i - 1; j >= 0; j--)
	{
		switch (toks[j].kind)
		{
			case RPAREN:
			case RBRACKET:
			case RBRACE:
				depth++;
			case LPAREN:
			case LBRACKET:
				if (!depth) return -1;
				depth--;
			case LBRACE:
				if (!depth) return j;
				depth--;
			case EOS:
				if (!depth && !statements) return -1;
			default:
				break;
		}
	}
	return -1;
}

<*
 True when the `.` at token `dot` starts a designator: `{ .x` or `, .x` inside an initializer.
*>
fn bool is_designator(syntax::Token[] toks, sz dot) @private
{
	if (dot < 1) return false;
	syntax::TokenKind k = toks[dot - 1].kind;
	return (k == LBRACE || k == COMMA) && enclosing_brace(toks, dot) >= 0;
}

<*
 The type of the field named after the designator `.` at token `dot`.
*>
fn Ty* designated_type(Context* c, syntax::Token[] toks, sz dot, int depth = 0) @private
{
	Ty* outer = expected_type(c, toks, enclosing_brace(toks, dot), depth + 1);
	if (!outer || outer.suffix.len || dot + 1 >= toks.len) return null;
	String name = c.ast.text({ toks[dot + 1].start, toks[dot + 1].len });
	if (try v = member_val({ .kind = VALUE, .ty = outer }, name)) return v.ty;
	return null;
}

<*
 The type written before the variable name at token `name`, `List{Foo}*` of `List{Foo}* x`, read
 from the tokens: the declaration being typed does not parse yet.
*>
fn Ty* declared_type(Context* c, syntax::Token[] toks, sz name) @private
{
	sz j = name - 1;
	while (j >= 0)
	{
		syntax::TokenKind k = toks[j].kind;
		if (k == RBRACE)   // generic arguments
		{
			int depth;
			for (; j >= 0; j--)
			{
				if (toks[j].kind == RBRACE) depth++;
				if (toks[j].kind == LBRACE && --depth == 0) break;
			}
			j--;
			continue;
		}
		if (k != TYPE_IDENT && k != SCOPE && k != IDENT && k != STAR && k != LBRACKET && k != RBRACKET
			&& k != INTEGER && k != QUESTION && !syntax::is_type_keyword(k)) break;
		j--;
	}
	sz start = j + 1;
	if (start >= name || (toks[start].kind == IDENT && toks[start + 1].kind != SCOPE)) return null;
	sz from = toks[start].start;
	return ty_from_text(c.ast.src[from:toks[name].start - from].trim(), c, {});
}

<*
 The type expected at token `at`, read from the tokens before it: the initializer type for a `{`
 after `(Foo)`, `Foo`, `Foo x =`, `x =`, `.field =`, `return`, a call argument or a positional
 element of another initializer; also the operand type after `==`, `!=` and `case`.
*>
fn Ty* expected_type(Context* c, syntax::Token[] toks, sz at, int depth = 0) @private
{
	if (at < 1 || at >= toks.len || depth > MAX_DEPTH) return null;
	sz prev = at - 1;
	syntax::Token t = toks[prev];
	switch (t.kind)
	{
		case RPAREN:   // `(Foo){`
			sz open = matching_open(toks, prev);
			if (open < 0 || open + 1 >= prev) return null;
			if (open > 0)
			{
				syntax::TokenKind k = toks[open - 1].kind;
				if (ends_operand(k) || (syntax::is_keyword(k) && k != RETURN)) return null;   // `f(x) {`, `if (x) {`
			}
			sz from = toks[open + 1].start;
			return ty_from_text(c.ast.src[from:t.start - from], c, {});
		case TYPE_IDENT:
			return mem::tnew(Ty, { .path = path_before(c.ast, toks, prev), .name = c.ast.text({ t.start, t.len }), .ctx = c });
		case EQ:
			if (prev >= 2 && is_name(toks[prev - 1].kind) && toks[prev - 2].kind == DOT && is_designator(toks, prev - 2))
			{
				return designated_type(c, toks, prev - 2, depth + 1);
			}
			if (try v = tokens_val(c, toks, prev)) if (v.kind == VALUE) return v.ty;
			return prev >= 2 && is_name(toks[prev - 1].kind) ? declared_type(c, toks, prev - 1) : null;
		case EQEQ:
		case NOT_EQUAL:
			if (try v = tokens_val(c, toks, prev)) if (v.kind == VALUE) return v.ty;
			return null;
		case CASE:   // `switch (x) { case `
			sz brace = enclosing_brace(toks, at, true);
			if (brace < 1 || toks[brace - 1].kind != RPAREN) return null;
			sz open = matching_open(toks, brace - 1);
			if (open < 1 || toks[open - 1].kind != SWITCH) return null;
			if (try v = tokens_val(c, toks, brace)) if (v.kind == VALUE) return v.ty;
			return null;
		case RETURN:
			if (!c.func || !c.func.type.span.len) return null;
			return ty_of_ref(c.func.type, c.ast, c, {});
		case LBRACE:
		case COMMA:
			sz brace = enclosing_brace(toks, at);
			if (brace >= 0) return element_type(c, toks, brace, at, depth + 1);
			if (t.kind == LBRACE) return null;
			nextcase LPAREN;
		case LPAREN:
			Call? call = call_at(c.uri, c.ast, toks[at].start);
			if (catch call) return null;
			syntax::Decl* f = call.func.decl;
			if (call.active >= f.params.len()) return null;
			return ty_of_ref(f.params[call.active].type, call.func.ast, ctx_of_resolved(call.func), {});
		default:
			return null;
	}
}

<*
 The type of the positional element at token `at` of the initializer opened at `brace`: the
 element type of an array, or the struct field at that position. None once designators are used.
*>
fn Ty* element_type(Context* c, syntax::Token[] toks, sz brace, sz at, int depth) @private
{
	sz index;
	int nest;
	for (sz i = brace + 1; i < at; i++)
	{
		switch (toks[i].kind)
		{
			case LPAREN:
			case LBRACKET:
			case LBRACE:
				nest++;
			case RPAREN:
			case RBRACKET:
			case RBRACE:
				nest--;
			case COMMA:
				if (!nest) index++;
			case DOT:
				if (!nest && is_designator(toks, i)) return null;
			default:
				break;
		}
	}
	Ty* outer = expected_type(c, toks, brace, depth + 1);
	if (!outer) return null;
	if (outer.suffix.ends_with("]"))
	{
		if (try v = index_val({ .kind = VALUE, .ty = outer })) return v.ty;
		return null;
	}
	if (outer.suffix.len) return null;
	List{Member} fields = initializer_fields(outer, "");
	if (index >= fields.len()) return null;
	if (try v = member_val({ .kind = VALUE, .ty = outer }, fields[index].r.decl.name)) return v.ty;
	return null;
}

<*
 The fields of initializer type `t` starting with `prefix`.
*>
fn List{Member} initializer_fields(Ty* t, String prefix) @private
{
	List{Member} out;
	out.tinit();
	if (t && !t.suffix.len) type_members(t, prefix, true, &out, false);
	return out;
}
