module ccu::index;
import std::collections::list, ccu::syntax;

<*
 The call around a position: the function, macro or method called and the argument the cursor is in.
*>
struct Call
{
	Resolved func;
	sz active;   // the index into func.decl.params; a method called on a value skips `self`
}

<*
 The innermost call whose argument list contains `offset`, read from the tokens so that it works
 while the arguments are being typed. The callee is inferred as a member receiver is (REQ-CORE-006).
 Temp allocations: call inside @pool.
*>
fn Call? call_at(String uri, syntax::Ast* ast, sz offset)
{
	syntax::Token[] toks = ast.lexed.tokens.array_view();
	sz n;        // tokens before the cursor
	foreach (t : toks)
	{
		if (t.kind == EOF || t.start >= offset) break;
		n++;
	}
	int depth;
	sz commas;
	for (sz i = n - 1; i >= 0; i--)
	{
		switch (toks[i].kind)
		{
			case RPAREN:
			case RBRACKET:
			case RBRACE:
				depth++;
			case LBRACKET:
			case LBRACE:
				if (!depth) return NOT_FOUND~;   // inside an initializer or subscript
				depth--;
			case EOS:
				if (!depth) return NOT_FOUND~;
			case COMMA:
				if (!depth) commas++;
			case LPAREN:
				if (depth)
				{
					depth--;
					continue;
				}
				if (!i || !ends_operand(toks[i - 1].kind)) return NOT_FOUND~;   // a group or a cast
				return call_of(uri, ast, toks, i, commas);
			default:
				break;
		}
	}
	return NOT_FOUND~;
}

fn Call? call_of(String uri, syntax::Ast* ast, syntax::Token[] toks, sz open, sz commas) @private
{
	Context* c = ctx_of(uri, ast, toks[open].start);
	Val v = tokens_val(c, toks, open)!;
	if (v.kind != FUNC) return NOT_FOUND~;
	Call call = { .func = v.func, .active = commas };
	syntax::Decl* d = v.func.decl;
	if (d.parent.span.len && open >= 2 && toks[open - 2].kind == DOT)
	{
		if (try recv = tokens_val(c, toks, open - 2)) if (recv.kind == VALUE) call.active++;
	}
	sz count = d.params.len();
	if (count && call.active >= count && d.params[count - 1].is_vararg) call.active = count - 1;
	return call;
}
