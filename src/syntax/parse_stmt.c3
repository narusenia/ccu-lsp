module ccu::syntax;
import std::collections::list;

<*
 Statement parser, following c3c's src/compiler/parse_stmt.c.

 A broken statement reports one error; `stmts` then skips to the end of it
 (`recover_stmt`) and goes on with the next one.
*>

fn Stmt* Parser.new_stmt(&self, StmtKind kind, uint start) @inline
{
	Stmt* s = alloc::new(self.a, Stmt);
	s.kind = kind;
	s.span.start = start;
	return s;
}

fn Stmt* Parser.close_stmt(&self, Stmt* s) @inline
{
	uint end = self.prev_end();
	s.span.len = end > s.span.start ? end - s.span.start : 0;
	return s;
}

fn Stmt*? Parser.stmt_error(&self, String message)
{
	self.error(message);
	return PARSE_FAILED~;
}

// --- Statement lists and recovery

<*
 Parses statements up to one of `ends`, which is not consumed.
 Reports `open` as never closed when the source ends first.
 @return "False when the statements are cut off by the end of the source or a declaration"
*>
fn bool Parser.stmts(&self, List{Stmt*}* out, TokenKind[] ends, sz open, String message)
{
	while (!contains(ends, self.kind()))
	{
		if (self.at(EOF) || self.at(RBRACE) || self.at_unclosed_body_end())
		{
			Token t = self.toks[open];
			self.ast.errors.push({ t.start, t.len, message });
			return false;
		}
		sz first = self.i;
		Stmt*? s = self.stmt();
		if (try s) @add(self.a, *out, s);
		if (self.cut)
		{
			while (self.ast.errors.len() > self.cut_errors) (void)self.ast.errors.pop();
			return false;
		}
		if (try s) continue;
		if (!self.recover_stmt(first)) return false;
	}
	return true;
}

<*
 Skips the broken statement that starts at token `first`: up to and including
 its ';' outside braces, up to a block that closes before a new line, or up to
 the '}' of the enclosing block. A ';' inside unclosed parentheses also ends it
 (`foo(;`), except in a `for` header.
 @return "False when the end of the source or a declaration was reached (the error is already reported)"
*>
fn bool Parser.recover_stmt(&self, sz first)
{
	self.i = first;
	bool is_for = self.at(FOR);
	int braces;
	int parens;
	while (true)
	{
		if (self.at(EOF) || (self.i > first && self.at_unclosed_body_end())) return false;
		TokenKind k = self.kind();
		if (braces == 0 && (parens == 0 || !is_for))
		{
			if (k == EOS)
			{
				self.advance();
				return true;
			}
			if (k == RBRACE && self.i > first) return true;
		}
		self.advance();
		switch (k)
		{
			case LBRACE:
				braces++;
			case RBRACE:
				if (braces == 0) continue;
				braces--;
				if (braces == 0 && (self.try_consume(EOS) || self.first_on_line())) return true;
			case LPAREN:
			case LBRACKET:
			case LVEC:
				parens++;
			case RPAREN:
			case RBRACKET:
			case RVEC:
				if (parens > 0) parens--;
			default:
				break;
		}
	}
}

<*
 Whether the current token is the first one on its line.
*>
fn bool Parser.first_on_line(&self)
{
	uint pos = self.toks[self.i].start;
	while (pos > 0)
	{
		char c = self.ast.src[pos - 1];
		if (c == '\n') return true;
		if (c != ' ' && c != '\t' && c != '\r') return false;
		pos--;
	}
	return true;
}

<*
 compound_stmt ::= '{' stmt* '}'
 A block cut off by the end of the source or a declaration keeps the statements before the cut
 and sets `cut`: the enclosing statements are kept as far as they got, and the enclosing blocks
 stop there.
*>
fn Stmt*? Parser.compound(&self)
{
	sz open = self.i;
	Stmt* s = self.new_stmt(COMPOUND, self.here().start);
	self.need(LBRACE)!;
	if (!self.stmts(&s.stmts, { RBRACE }, open, "This bracket is never closed."))
	{
		if (!self.cut)
		{
			self.cut = true;
			self.cut_errors = self.ast.errors.len();
		}
		return self.close_stmt(s);
	}
	self.advance();
	return self.close_stmt(s);
}

<*
 short_body ::= '=>' expr ';'?
 Without `;` only for lambdas and calls with a trailing body (`=> @pool() { ... }`).
 Like c3c, the body becomes `{ return expr; }` (an expression statement for a trailing-body call).
*>
fn Stmt*? Parser.short_body(&self, bool is_lambda)
{
	Stmt* body = self.new_stmt(COMPOUND, self.here().start);
	self.advance();
	Stmt* ret = self.new_stmt(RETURN, self.here().start);
	ret.expr = self.expr()!;
	self.close_stmt(ret);
	@add(self.a, body.stmts, ret);
	if (ret.expr.kind == CALL && ret.expr.body)
	{
		ret.kind = EXPR;
		if (!is_lambda) self.try_consume(EOS);
	}
	else if (!is_lambda)
	{
		self.need_eos()!;
	}
	return self.close_stmt(body);
}

// --- Statements

fn Stmt*? Parser.stmt(&self)
{
	uint start = self.here().start;
	TokenKind k = self.kind();
	switch (k)
	{
		case LBRACE:
			return self.compound();
		case HASH_IDENT:
		case IDENT:
		case CONST_IDENT:
			return self.decl_or_expr_stmt();
		case VAR:
			Stmt* s = self.new_stmt(DECLARE, start);
			@add(self.a, s.decls, self.var_decl()!);
			self.need_eos()!;
			return self.close_stmt(s);
		case TLOCAL:
		case STATIC:
		case CONST:
			return self.declaration_stmt();
		case RETURN:
			self.advance();
			Stmt* s = self.new_stmt(RETURN, start);
			if (!self.at(EOS)) s.expr = self.expr()!;
			self.need_eos()!;
			return self.close_stmt(s);
		case IF:
			return self.if_stmt();
		case WHILE:
			return self.while_stmt();
		case DEFER:
			return self.defer_stmt();
		case SWITCH:
			return self.switch_stmt();
		case DO:
			return self.do_stmt();
		case FOR:
			return self.for_stmt();
		case FOREACH:
		case FOREACH_R:
			return self.foreach_stmt();
		case CONTINUE:
		case BREAK:
			self.advance();
			Stmt* s = self.new_stmt(k == BREAK ? BREAK : CONTINUE, start);
			if (self.at(CONST_IDENT))
			{
				s.label = self.here();
				self.advance();
			}
			self.need_eos()!;
			return self.close_stmt(s);
		case NEXTCASE:
			return self.nextcase_stmt();
		case ASM:
			return self.asm_stmt();
		case ASSERT:
			return self.assert_stmt();
		case CASE:
			return self.stmt_error("'case' was found outside of 'switch', did you mismatch a '{ }' pair?");
		case DEFAULT:
			return self.stmt_error("'default' was found outside of 'switch', did you mismatch a '{ }' pair?");
		case CT_ECHO:
			self.advance();
			Stmt* s = self.new_stmt(CT_ECHO, start);
			s.expr = self.constant_expr()!;
			self.need_eos()!;
			return self.close_stmt(s);
		case CT_ASSERT:
			self.advance();
			Stmt* s = self.new_stmt(CT_ASSERT, start);
			s.expr = self.constant_expr()!;
			if (self.try_consume(COLON))
			{
				do
				{
					@add(self.a, s.args, self.constant_expr()!);
				}
				while (self.try_consume(COMMA));
			}
			self.need_eos()!;
			return self.close_stmt(s);
		case CT_ERROR:
			self.advance();
			Stmt* s = self.new_stmt(CT_ERROR, start);
			do
			{
				@add(self.a, s.args, self.constant_expr()!);
			}
			while (self.try_consume(COMMA));
			self.need_eos()!;
			return self.close_stmt(s);
		case CT_EXPAND:
			self.advance();
			Stmt* s = self.new_stmt(CT_EXPAND, start);
			self.need(LPAREN)!;
			s.expr = self.expr()!;
			self.need(RPAREN)!;
			self.need_eos()!;
			return self.close_stmt(s);
		case CT_IF:
			return self.ct_if_stmt();
		case CT_SWITCH:
			return self.ct_switch_stmt();
		case CT_FOREACH:
			return self.ct_foreach_stmt();
		case CT_FOR:
			return self.ct_for_stmt();
		case EOS:
			self.advance();
			return self.close_stmt(self.new_stmt(NOP, start));
		case EOF:
			return self.stmt_error("Reached the end of the file when expecting a statement.");
		case RPAREN:
		case RBRACE:
		case RBRACKET:
			return self.stmt_error(string::format(self.a, "Mismatched '%s' found.", k.text));
		case TRY:
		case CATCH:
			return self.stmt_error(string::format(self.a, "'%s' can only be used when unwrapping an optional, did you mean '%s?'?", k.text, k.text));
		default:
			if (self.is_typelike()) return self.decl_or_expr_stmt();
			if (k != FN && starts_expr(k))
			{
				Stmt* s = self.new_stmt(EXPR, start);
				s.expr = self.expr()!;
				self.need_eos()!;
				return self.close_stmt(s);
			}
			return self.stmt_error(string::format(self.a, "Unexpected '%s' found when expecting a statement.", k.text));
	}
}

<*
 decl_or_expr_stmt ::= type local_decls ';' | expr ';'
*>
fn Stmt*? Parser.decl_or_expr_stmt(&self)
{
	uint start = self.here().start;
	Expr* e = self.expr()!;
	if (e.kind == TYPE)
	{
		Stmt* s = self.local_decls(e.type, start)!;
		self.need_eos()!;
		return self.close_stmt(s);
	}
	if (self.at(IDENT) && e.kind == IDENT)
	{
		self.ast.errors.push({ e.span.start, e.span.len, "Expected a type here." });
		return PARSE_FAILED~;
	}
	Stmt* s = self.new_stmt(EXPR, start);
	s.expr = e;
	self.need_eos()!;
	return self.close_stmt(s);
}

<*
 declaration_stmt ::= CONST type? CONST_IDENT attributes '=' expr ';'
                    | (TLOCAL | STATIC)? type local_decls ';'
*>
fn Stmt*? Parser.declaration_stmt(&self)
{
	uint start = self.here().start;
	sz first = self.i;
	if (self.try_consume(CONST))
	{
		Stmt* s = self.new_stmt(DECLARE, start);
		Decl* d = self.new_decl(CONST, first, null);
		if (!self.at(CONST_IDENT) && !self.type(&d.type)) return PARSE_FAILED~;
		if (!self.at(CONST_IDENT)) return self.stmt_error("A constant name was expected here, did you forget it?");
		self.set_name(d);
		self.advance();
		if (!self.attributes(d)) return PARSE_FAILED~;
		self.need(EQ)!;
		d.init = self.expr()!;
		self.finish(d);
		@add(self.a, s.decls, d);
		self.need_eos()!;
		return self.close_stmt(s);
	}
	if (!self.try_consume(TLOCAL)) self.try_consume(STATIC);
	TypeRef* type = alloc::new(self.a, TypeRef);
	if (!self.type(type)) return PARSE_FAILED~;
	Stmt* s = self.local_decls(type, start)!;
	self.need_eos()!;
	return self.close_stmt(s);
}

<*
 local_decls ::= local_decl_after_type (',' local_decl_after_type)*
*>
fn Stmt*? Parser.local_decls(&self, TypeRef* type, uint start)
{
	Stmt* s = self.new_stmt(DECLARE, start);
	Decl* d = self.local_decl_after_type(type, start)!;
	@add(self.a, s.decls, d);
	if (self.at(LBRACKET) && !d.init)
	{
		return self.stmt_error(string::format(self.a, "This looks like the beginning of a declaration with the format 'int %s[4]' which is a c-style array declaration. In C3, you need to use something like 'int[4] %s' instead.", d.name, d.name));
	}
	if (d.init || d.attrs.len())
	{
		if (self.at(COMMA) && self.peek() == IDENT)
		{
			return self.stmt_error(d.init ? "Multiple variable declarations cannot use initialization." : "Multiple variable declarations must have attributes at the end.");
		}
		return s;
	}
	while (self.try_consume(COMMA))
	{
		d = self.local_decl_after_type(type, self.here().start)!;
		if (d.init) return self.stmt_error("Multiple variable declarations cannot use initialization.");
		@add(self.a, s.decls, d);
	}
	return s;
}

<*
 local_decl_after_type ::= (CT_IDENT | IDENT attributes) ('=' expr)?
*>
fn Decl*? Parser.local_decl_after_type(&self, TypeRef* type, uint start)
{
	if (self.at(LPAREN))
	{
		self.error("Expected '{'.");
		return PARSE_FAILED~;
	}
	Decl* d = alloc::new(self.a, Decl);
	d.kind = VAR;
	d.type = *type;
	d.span.start = start;
	switch (self.kind())
	{
		case CT_IDENT:
			self.set_name(d);
			self.advance();
		case IDENT:
			self.set_name(d);
			self.advance();
			if (!self.attributes(d)) return PARSE_FAILED~;
		case TYPE_IDENT:
		case CONST_IDENT:
			self.error("A variable name cannot start with a capital letter.");
			return PARSE_FAILED~;
		default:
			if (is_type_keyword(self.kind()))
			{
				self.error("A type cannot be used as a variable name, you must use a different identifier.");
			}
			else if (is_keyword(self.kind()))
			{
				self.error("You cannot use a keyword as variable name, pick something else please.");
			}
			else
			{
				self.error("A variable name was expected.");
			}
			return PARSE_FAILED~;
	}
	if (self.try_consume(EQ)) d.init = self.expr()!;
	self.finish(d);
	return d;
}

<*
 var_decl ::= VAR (IDENT attributes '=' expr | (CT_IDENT | CT_TYPE_IDENT) ('=' expr)?)
*>
fn Decl*? Parser.var_decl(&self)
{
	sz first = self.i;
	self.advance();
	Decl* d = self.new_decl(VAR, first, null);
	switch (self.kind())
	{
		case CONST_IDENT:
			self.error("Constants must be declared using 'const' not 'var'.");
			return PARSE_FAILED~;
		case IDENT:
			self.set_name(d);
			self.advance();
			if (!self.attributes(d)) return PARSE_FAILED~;
			if (!self.try_consume(EQ))
			{
				self.error("'var' must always have an initial value, or the type cannot be inferred.");
				return PARSE_FAILED~;
			}
			d.init = self.expr()!;
		case CT_IDENT:
		case CT_TYPE_IDENT:
			self.set_name(d);
			self.advance();
			if (self.at(AT_IDENT) || self.at(AT_TYPE_IDENT))
			{
				self.error("Attributes are not allowed on compile time variables.");
				return PARSE_FAILED~;
			}
			if (self.try_consume(EQ)) d.init = self.expr()!;
		default:
			self.error("Expected a compile time variable name ('$Foo' or '$foo').");
			return PARSE_FAILED~;
	}
	self.finish(d);
	return d;
}

<*
 optional_label ::= (CONST_IDENT ':')?
*>
fn void? Parser.label(&self, Stmt* s)
{
	if (!self.at(CONST_IDENT)) return;
	s.label = self.here();
	self.advance();
	if (self.try_consume(COLON)) return;
	self.ast.errors.push({ s.label.start, s.label.len, "The name must be followed by a ':', did you forget it?" });
	return PARSE_FAILED~;
}

<*
 Reports a missing body (c3c's CHECK_HAS_BODY).
*>
fn void? Parser.need_body(&self, String what)
{
	if (!self.at(RBRACE) && !self.at(RPAREN)) return;
	uint end = self.prev_end();
	self.ast.errors.push({ end, 0, string::format(self.a, "The body of %s statement was expected here.", what) });
	return PARSE_FAILED~;
}

<*
 if_stmt ::= IF optional_label '(' cond ')' stmt (ELSE stmt)?
*>
fn Stmt*? Parser.if_stmt(&self)
{
	Stmt* s = self.new_stmt(IF, self.here().start);
	self.advance();
	self.label(s)!;
	self.need(LPAREN)!;
	s.expr = self.cond()!;
	if (self.at(IDENT) || self.at(CONST))
	{
		return self.stmt_error("Finding an identifier here was surprising - did you forget '||' or '&&' or the ending ')' character?");
	}
	self.need(RPAREN)!;
	self.need_body("an if")!;
	s.body = self.stmt()!;
	if (self.try_consume(ELSE))
	{
		self.need_body("an else")!;
		s.else_body = self.stmt()!;
	}
	return self.close_stmt(s);
}

<*
 while_stmt ::= WHILE optional_label '(' cond ')' stmt
*>
fn Stmt*? Parser.while_stmt(&self)
{
	Stmt* s = self.new_stmt(WHILE, self.here().start);
	self.advance();
	self.label(s)!;
	self.need(LPAREN)!;
	s.expr = self.cond()!;
	self.need(RPAREN)!;
	self.need_body("a while")!;
	s.body = self.stmt()!;
	return self.close_stmt(s);
}

<*
 do_stmt ::= DO optional_label stmt (WHILE '(' expr ')')? ';'
*>
fn Stmt*? Parser.do_stmt(&self)
{
	Stmt* s = self.new_stmt(DO, self.here().start);
	self.advance();
	self.label(s)!;
	self.need_body("a do")!;
	s.body = self.stmt()!;
	if (!self.try_consume(EOS))
	{
		self.need(WHILE)!;
		self.need(LPAREN)!;
		s.expr = self.expr()!;
		self.need(RPAREN)!;
		self.need_eos()!;
	}
	return self.close_stmt(s);
}

<*
 for_stmt ::= FOR optional_label '(' expr_list? ';' cond? ';' expr_list? ')' stmt
*>
fn Stmt*? Parser.for_stmt(&self)
{
	Stmt* s = self.new_stmt(FOR, self.here().start);
	self.advance();
	self.label(s)!;
	self.need(LPAREN)!;
	if (!self.try_consume(EOS))
	{
		s.init = self.expr_list(false)!;
		self.need_eos()!;
	}
	if (!self.try_consume(EOS))
	{
		s.expr = self.cond()!;
		self.need_eos()!;
	}
	if (!self.try_consume(RPAREN))
	{
		s.incr = self.expr_list(false)!;
		self.need(RPAREN)!;
	}
	self.need_body("a for")!;
	s.body = self.stmt()!;
	return self.close_stmt(s);
}

<*
 foreach_var ::= '&'? IDENT | type '&'? IDENT
*>
fn Decl*? Parser.foreach_var(&self)
{
	sz first = self.i;
	bool by_ref = self.try_consume(AMP);
	Expr* e = self.precedence(PREC_PRIMARY)!;
	Decl* d = self.new_decl(VAR, first, null);
	if (e.kind == TYPE)
	{
		if (by_ref)
		{
			self.ast.errors.push({ e.span.start, e.span.len, "Expected an identifier after '&'." });
			return PARSE_FAILED~;
		}
		d.type = *e.type;
		by_ref = self.try_consume(AMP);
		if (!self.at(IDENT))
		{
			self.error("Expected an identifier after the type.");
			return PARSE_FAILED~;
		}
		self.set_name(d);
		self.advance();
	}
	else
	{
		if (e.kind != IDENT || e.path.len)
		{
			self.ast.errors.push({ e.span.start, e.span.len, "Expected a plain identifier after '&'." });
			return PARSE_FAILED~;
		}
		d.name = e.name;
		d.name_span = e.span;
	}
	d.is_ref = by_ref;
	self.finish(d);
	return d;
}

<*
 foreach_stmt ::= (FOREACH | FOREACH_R) optional_label '(' foreach_var (',' foreach_var)? ':' expr ')' stmt
*>
fn Stmt*? Parser.foreach_stmt(&self)
{
	Stmt* s = self.new_stmt(FOREACH, self.here().start);
	if (self.at(FOREACH_R)) s.op = FOREACH_R;
	self.advance();
	self.label(s)!;
	self.need(LPAREN)!;
	@add(self.a, s.decls, self.foreach_var()!);
	if (self.try_consume(COMMA)) @add(self.a, s.decls, self.foreach_var()!);
	self.need(COLON)!;
	s.expr = self.expr()!;
	self.need(RPAREN)!;
	self.need_body("a foreach")!;
	s.body = self.stmt()!;
	return self.close_stmt(s);
}

<*
 defer_stmt ::= DEFER (TRY | CATCH | '(' CATCH IDENT ')')? stmt
*>
fn Stmt*? Parser.defer_stmt(&self)
{
	Stmt* s = self.new_stmt(DEFER, self.here().start);
	self.advance();
	if (self.at(TRY) || self.at(CATCH))
	{
		s.op = self.kind();
		self.advance();
	}
	else if (self.at(LPAREN) && self.peek() == CATCH)
	{
		s.op = CATCH;
		self.advance();
		self.advance();
		if (!self.at(IDENT)) return self.stmt_error("A identifier was expected.");
		Decl* d = self.new_decl(VAR, self.i, null);
		self.set_name(d);
		self.advance();
		self.finish(d);
		@add(self.a, s.decls, d);
		self.need(RPAREN)!;
	}
	self.need_body("a defer")!;
	s.body = self.stmt()!;
	return self.close_stmt(s);
}

<*
 switch_stmt ::= SWITCH optional_label ('(' cond ')')? '@jump'? '{' (case_stmt | default_stmt)* '}'
*>
fn Stmt*? Parser.switch_stmt(&self)
{
	Stmt* s = self.new_stmt(SWITCH, self.here().start);
	self.advance();
	self.label(s)!;
	if (self.try_consume(LPAREN))
	{
		s.expr = self.cond()!;
		self.need(RPAREN)!;
	}
	if (self.at(AT_IDENT))
	{
		if (self.text() != "@jump") return self.stmt_error("Only '@jump' is allowed after a switch.");
		self.advance();
	}
	sz open = self.i;
	self.need(LBRACE)!;
	while (!self.try_consume(RBRACE))
	{
		switch (self.kind())
		{
			case CASE:
			case DEFAULT:
				@add(self.a, s.stmts, self.case_stmt(open, "This bracket is never closed.")!);
			case EOF:
				Token t = self.toks[open];
				self.ast.errors.push({ t.start, t.len, "This bracket is never closed." });
				return PARSE_FAILED~;
			default:
				return self.stmt_error("A 'case' or 'default' would be needed here.");
		}
	}
	return self.close_stmt(s);
}

<*
 case_stmt ::= (CASE | CT_CASE) expr ('..' expr)? ':' stmt*
 default_stmt ::= (DEFAULT | CT_DEFAULT) ':' stmt*
*>
fn Stmt*? Parser.case_stmt(&self, sz open, String message)
{
	TokenKind k = self.kind();
	bool is_default = k == DEFAULT || k == CT_DEFAULT;
	Stmt* s = self.new_stmt(is_default ? DEFAULT : CASE, self.here().start);
	s.op = k;
	self.advance();
	if (!is_default)
	{
		Expr* e = self.expr()!;
		if (self.at(DOTDOT))
		{
			Expr* range = self.new_expr(RANGE, e.span.start);
			range.op = DOTDOT;
			range.left = e;
			self.advance();
			range.right = self.expr()!;
			e = self.close(range);
		}
		s.expr = e;
		if (!self.try_consume(COLON))
		{
			self.ast.errors.push({ e.span.end(), 0, "Missing ':' after case" });
			return PARSE_FAILED~;
		}
	}
	else if (!self.try_consume(COLON))
	{
		return self.stmt_error("Expected ':' after 'default'.");
	}
	TokenKind[4] ends = k == CASE || k == DEFAULT ? { CASE, DEFAULT, RBRACE, CT_ENDSWITCH } : { CT_CASE, CT_DEFAULT, RBRACE, CT_ENDSWITCH };
	if (!self.stmts(&s.stmts, &ends, open, message)) return PARSE_FAILED~;
	return self.close_stmt(s);
}

<*
 nextcase_stmt ::= NEXTCASE ((CONST_IDENT ':')? (DEFAULT | expr))? ';'
*>
fn Stmt*? Parser.nextcase_stmt(&self)
{
	Stmt* s = self.new_stmt(NEXTCASE, self.here().start);
	self.advance();
	if (!self.try_consume(EOS))
	{
		if (self.at(CONST_IDENT) && self.peek() == COLON)
		{
			s.label = self.here();
			self.advance();
			self.advance();
		}
		if (self.try_consume(DEFAULT))
		{
			s.op = DEFAULT;
		}
		else
		{
			s.expr = self.expr()!;
		}
		self.need_eos()!;
	}
	return self.close_stmt(s);
}

<*
 assert_stmt ::= ASSERT '(' expr (',' constant_expr (',' expr)*)? ')' ';'
*>
fn Stmt*? Parser.assert_stmt(&self)
{
	Stmt* s = self.new_stmt(ASSERT, self.here().start);
	self.advance();
	if (!self.try_consume(LPAREN)) return self.stmt_error("'assert' needs a '(' here, did you forget it?");
	s.expr = self.expr()!;
	if (self.try_consume(COMMA))
	{
		@add(self.a, s.args, self.constant_expr()!);
		while (self.try_consume(COMMA)) @add(self.a, s.args, self.expr()!);
	}
	if (!self.try_consume(RPAREN)) return self.stmt_error("The ending ')' was expected here.");
	self.need_eos()!;
	return self.close_stmt(s);
}

<*
 asm_stmt ::= ASM attributes? '{' ... '}' | ASM '(' expr ')' attributes? ';'
 The instructions of an asm block are not parsed.
*>
fn Stmt*? Parser.asm_stmt(&self)
{
	Stmt* s = self.new_stmt(ASM, self.here().start);
	self.advance();
	while (self.at(AT_IDENT)) self.advance();
	if (self.at(LBRACE))
	{
		if (catch self.skip_group()) return PARSE_FAILED~;
		return self.close_stmt(s);
	}
	self.need(LPAREN)!;
	s.expr = self.expr()!;
	self.need(RPAREN)!;
	while (self.at(AT_IDENT)) self.advance();
	self.need_eos()!;
	return self.close_stmt(s);
}

// --- Compile time statements

<*
 Statements up to one of `ends`, as a COMPOUND.
*>
fn Stmt*? Parser.ct_body(&self, TokenKind[] ends, sz open, String message)
{
	Stmt* s = self.new_stmt(COMPOUND, self.here().start);
	if (!self.stmts(&s.stmts, ends, open, message)) return PARSE_FAILED~;
	return self.close_stmt(s);
}

<*
 ct_if_stmt ::= CT_IF expr ':' stmt* (CT_ELSE stmt*)? CT_ENDIF
*>
fn Stmt*? Parser.ct_if_stmt(&self)
{
	sz open = self.i;
	Stmt* s = self.new_stmt(CT_IF, self.here().start);
	self.advance();
	s.expr = self.expr()!;
	self.need(COLON)!;
	s.body = self.ct_body({ CT_ELSE, CT_ENDIF }, open, "Expected '$endif' for '$if'")!;
	if (self.try_consume(CT_ELSE)) s.else_body = self.ct_body({ CT_ENDIF }, open, "Expected '$endif' for '$if'")!;
	self.need(CT_ENDIF)!;
	return self.close_stmt(s);
}

<*
 ct_switch_stmt ::= CT_SWITCH constant_expr? ':' (ct_case | ct_default)* CT_ENDSWITCH
*>
fn Stmt*? Parser.ct_switch_stmt(&self)
{
	sz open = self.i;
	Stmt* s = self.new_stmt(CT_SWITCH, self.here().start);
	self.advance();
	if (!self.at(COLON))
	{
		if (self.at(CT_CASE))
		{
			self.ast.errors.push({ self.prev_end(), 0, "Expected ':' after '$switch'." });
			return PARSE_FAILED~;
		}
		s.expr = self.constant_expr()!;
	}
	self.need(COLON)!;
	while (!self.try_consume(CT_ENDSWITCH))
	{
		switch (self.kind())
		{
			case CT_CASE:
			case CT_DEFAULT:
				@add(self.a, s.stmts, self.case_stmt(open, "Expected '$endswitch' for '$switch'")!);
			case EOF:
				Token t = self.toks[open];
				self.ast.errors.push({ t.start, t.len, "Expected '$endswitch' for '$switch'" });
				return PARSE_FAILED~;
			default:
				return self.stmt_error("A '$case' or '$default' would be needed here.");
		}
	}
	return self.close_stmt(s);
}

<*
 ct_foreach_stmt ::= CT_FOREACH CT_IDENT (',' CT_IDENT)? ':' expr ':' stmt* CT_ENDFOREACH
*>
fn Stmt*? Parser.ct_foreach_stmt(&self)
{
	sz open = self.i;
	Stmt* s = self.new_stmt(CT_FOREACH, self.here().start);
	self.advance();
	while (true)
	{
		if (!self.at(CT_IDENT)) return self.stmt_error("Expected a compile time variable");
		Decl* d = self.new_decl(VAR, self.i, null);
		self.set_name(d);
		self.advance();
		self.finish(d);
		@add(self.a, s.decls, d);
		if (s.decls.len() > 1 || !self.try_consume(COMMA)) break;
	}
	if (!self.try_consume(COLON)) return self.stmt_error("Expected ':'.");
	s.expr = self.expr()!;
	if (!self.try_consume(COLON)) return self.stmt_error("Expected ':'.");
	s.body = self.ct_body({ CT_ENDFOREACH }, open, "Expected '$endforeach' for '$foreach'")!;
	self.advance();
	return self.close_stmt(s);
}

<*
 ct_for_stmt ::= CT_FOR ct_expr_list? ';' expr ';' ct_expr_list? ':' stmt* CT_ENDFOR
*>
fn Stmt*? Parser.ct_for_stmt(&self)
{
	sz open = self.i;
	Stmt* s = self.new_stmt(CT_FOR, self.here().start);
	self.advance();
	if (!self.at(EOS)) s.init = self.expr_list(true)!;
	self.need_eos()!;
	s.expr = self.expr()!;
	self.need_eos()!;
	if (!self.at(COLON)) s.incr = self.expr_list(true)!;
	self.need(COLON)!;
	s.body = self.ct_body({ CT_ENDFOR }, open, "Expected '$endfor' for '$for'")!;
	self.advance();
	return self.close_stmt(s);
}
