module csq::syntax;
import std::collections::list;

<*
 Expression parser: a Pratt parser following c3c's src/compiler/parse_expr.c,
 with the same precedence table. Failing functions report one error and
 return PARSE_FAILED; the statement parser recovers.
*>

// c3c's Precedence (enums.h).
const int PREC_NONE = 0;
const int PREC_ASSIGNMENT = 1;
const int PREC_TERNARY = 2;
const int PREC_OR = 3;
const int PREC_AND = 4;
const int PREC_RELATIONAL = 5;
const int PREC_ADDITIVE = 6;
const int PREC_ORELSE = 7;
const int PREC_BIT = 8;
const int PREC_SHIFT = 9;
const int PREC_MULTIPLICATIVE = 10;
const int PREC_UNARY = 11;
const int PREC_CALL = 12;
const int PREC_PRIMARY = 13;

<*
 The precedence of `k` as an infix or postfix operator (c3c's rules table); PREC_NONE if it is none.
*>
fn int infix_precedence(TokenKind k)
{
	switch (k)
	{
		case EQ:
		case PLUS_ASSIGN:
		case MINUS_ASSIGN:
		case MULT_ASSIGN:
		case MOD_ASSIGN:
		case DIV_ASSIGN:
		case BIT_XOR_ASSIGN:
		case BIT_AND_ASSIGN:
		case BIT_OR_ASSIGN:
		case SHR_ASSIGN:
		case SHL_ASSIGN:
		case CT_CONCAT_ASSIGN:
			return PREC_ASSIGNMENT;
		case QUESTION:
		case CT_TERNARY:
			return PREC_TERNARY;
		case OR:
		case CT_OR:
			return PREC_OR;
		case AND:
		case CT_AND:
			return PREC_AND;
		case EQEQ:
		case NOT_EQUAL:
		case GREATER:
		case GREATER_EQ:
		case LESS:
		case LESS_EQ:
			return PREC_RELATIONAL;
		case PLUS:
		case MINUS:
		case CT_CONCAT:
			return PREC_ADDITIVE;
		case QUESTQUEST:
		case ELVIS:
			return PREC_ORELSE;
		case BIT_XOR:
		case BIT_OR:
		case AMP:
			return PREC_BIT;
		case SHL:
		case SHR:
			return PREC_SHIFT;
		case STAR:
		case DIV:
		case MOD:
			return PREC_MULTIPLICATIVE;
		case PLUSPLUS:
		case MINUSMINUS:
		case LPAREN:
		case BANGBANG:
		case LBRACKET:
		case DOT:
		case BANG:
		case BIT_NOT:
			return PREC_CALL;
		case LBRACE:
			return PREC_PRIMARY;
		default:
			return PREC_NONE;
	}
}

<*
 Whether `k` can start an expression (c3c's parse_current_is_expr).
*>
fn bool starts_expr(TokenKind k)
{
	switch (k)
	{
		case TYPE_IDENT:
		case CT_TYPE_IDENT:
		case CT_TYPEOF:
		case CT_TYPEFROM:
		case PLUSPLUS:
		case MINUSMINUS:
		case LPAREN:
		case BANGBANG:
		case LBRACE:
		case MINUS:
		case PLUS:
		case STAR:
		case BANG:
		case BYTES:
		case BIT_NOT:
		case AMP:
		case TRUE:
		case FALSE:
		case NULL:
		case LENGTHOF:
		case INTEGER:
		case BUILTIN:
		case CHAR_LITERAL:
		case STRING:
		case REAL:
		case AND:
		case CT_AND:
		case IDENT:
		case CT_IDENT:
		case CONST_IDENT:
		case CT_CONST_IDENT:
		case HASH_IDENT:
		case AT_IDENT:
		case ELLIPSIS:
		case FN:
		case CT_DEFINED:
		case CT_EMBED:
		case CT_EVAL:
		case CT_FEATURE:
		case CT_FEAT:
		case CT_REFLECT:
		case CT_STRINGIFY:
		case CT_VAARG:
			return true;
		default:
			return is_type_keyword(k);
	}
}

// --- Helpers

fn uint Parser.prev_end(&self) @inline
{
	if (self.i == 0) return 0;
	Token t = self.toks[self.i - 1];
	return t.start + t.len;
}

fn Expr* Parser.new_expr(&self, ExprKind kind, uint start) @inline
{
	Expr* e = alloc::new(self.a, Expr);
	e.kind = kind;
	e.span.start = start;
	return e;
}

<*
 Ends the span of `e` at the previous token.
*>
fn Expr* Parser.close(&self, Expr* e) @inline
{
	uint end = self.prev_end();
	e.span.len = end > e.span.start ? end - e.span.start : 0;
	return e;
}

<*
 Reports an error at the current token.
*>
fn Expr*? Parser.expr_error(&self, String message)
{
	self.error(message);
	return PARSE_FAILED~;
}

<*
 Reports an error at the previous token (c3c's PRINT_ERROR_LAST).
*>
fn Expr*? Parser.expr_error_last(&self, String message)
{
	Token t = self.toks[self.i > 0 ? self.i - 1 : 0];
	self.ast.errors.push({ t.start, t.len, message });
	return PARSE_FAILED~;
}

<*
 Consumes `kind` or reports "Expected '<kind>'." (c3c's CONSUME_OR_RET).
*>
fn void? Parser.need(&self, TokenKind kind)
{
	if (self.try_consume(kind)) return;
	self.error(string::format(self.a, "Expected '%s'.", kind.text));
	return PARSE_FAILED~;
}

<*
 Consumes a ';', or reports a missing one after the previous token.
*>
fn void? Parser.need_eos(&self)
{
	if (self.try_consume(EOS)) return;
	uint end = self.prev_end();
	self.ast.errors.push({ end, 0, "Expected ';'" });
	return PARSE_FAILED~;
}

// --- Entry points

fn Expr*? Parser.expr(&self) => self.precedence(PREC_ASSIGNMENT);

fn Expr*? Parser.constant_expr(&self) => self.precedence(PREC_ASSIGNMENT + 1);

fn Expr*? Parser.precedence(&self, int prec)
{
	TokenKind k = self.kind();
	if (!starts_expr(k))
	{
		if (k == TRY || k == CATCH)
		{
			return self.expr_error(string::format(self.a, "'%s' can only be used in if/while conditionals or defer, it cannot be used standalone.", k.text));
		}
		if (is_keyword(k)) return self.expr_error(string::format(self.a, "'%s' is a keyword and not an expression, it can't be used here.", k.text));
		return self.expr_error("An expression was expected.");
	}
	Expr* left = self.prefix()!;
	return self.infix_loop(left, prec);
}

fn Expr*? Parser.infix_loop(&self, Expr* left, int prec)
{
	while (true)
	{
		TokenKind k = self.kind();
		if (prec > infix_precedence(k)) return left;
		// c3c: no `{ ... }.x`.
		if (k == DOT && left.kind == INITIALIZER && !left.type) return left;
		left = self.infix(left)!;
	}
}

// --- Prefix rules

fn Expr*? Parser.prefix(&self)
{
	uint start = self.here().start;
	TokenKind k = self.kind();
	switch (k)
	{
		case IDENT:
			return self.ident_expr();
		case CONST_IDENT:
		case AT_IDENT:
			Expr* e = self.new_expr(IDENT, start);
			e.name = self.text();
			self.advance();
			return self.close(e);
		case CT_IDENT:
		case HASH_IDENT:
			Expr* e = self.new_expr(k == CT_IDENT ? CT_IDENT : HASH_IDENT, start);
			e.name = self.text();
			self.advance();
			return self.close(e);
		case CT_CONST_IDENT:
			return self.expr_error("Compile time identifiers may not be constants.");
		case CT_VAARG:
			Expr* e = self.new_expr(VAARG, start);
			self.advance();
			return self.close(e);
		case BUILTIN:
			switch (self.peek())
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
					break;
				default:
					return self.expr_error("Unexpected '$$', did you mean to write a builtin?");
			}
			self.advance();
			Expr* e = self.new_expr(BUILTIN, start);
			e.name = self.text();
			self.advance();
			return self.close(e);
		case INTEGER:
		case REAL:
		case CHAR_LITERAL:
		case TRUE:
		case FALSE:
		case NULL:
			Expr* e = self.new_expr(LITERAL, start);
			e.op = k;
			self.advance();
			return self.close(e);
		case STRING:
		case BYTES:
			// Adjacent literals are joined.
			Expr* e = self.new_expr(LITERAL, start);
			e.op = k;
			while (self.at(k)) self.advance();
			return self.close(e);
		case LPAREN:
			return self.grouping_expr();
		case LBRACE:
			return self.initializer_list(start, null);
		case ELLIPSIS:
			Expr* e = self.new_expr(SPLAT, start);
			self.advance();
			e.left = self.expr()!;
			return self.close(e);
		case FN:
			return self.lambda();
		case CT_DEFINED:
		case CT_EMBED:
		case CT_EVAL:
		case CT_FEATURE:
		case CT_FEAT:
		case CT_REFLECT:
		case CT_STRINGIFY:
		case LENGTHOF:
			return self.ct_call();
		case CT_AND:
			return self.expr_error("'&&&' is the compile time '&&' operator. If you want to take a temp address of an address, use () or space to clarify the intent, e.g. '&&(&a)'.");
		case PLUSPLUS:
		case MINUSMINUS:
		case BANGBANG:
		case MINUS:
		case PLUS:
		case STAR:
		case BANG:
		case BIT_NOT:
		case AMP:
		case AND:
			Expr* e = self.new_expr(UNARY, start);
			e.op = k;
			self.advance();
			e.left = self.precedence(PREC_UNARY)!;
			return self.close(e);
		default:
			return self.type_expr(self.i);
	}
}

<*
 identifier_starting_expression ::= path? (IDENT | CONST_IDENT | AT_IDENT | type_expr)
*>
fn Expr*? Parser.ident_expr(&self)
{
	sz first = self.i;
	uint start = self.here().start;
	while (self.at(IDENT) && self.peek() == SCOPE)
	{
		self.advance();
		self.advance();
	}
	switch (self.kind())
	{
		case IDENT:
		case CONST_IDENT:
		case AT_IDENT:
			Expr* e = self.new_expr(IDENT, start);
			if (self.i > first)
			{
				Token last = self.toks[self.i - 2];
				e.path = self.ast.src[start : last.start + last.len - start];
			}
			e.name = self.text();
			self.advance();
			return self.close(e);
		case TYPE_IDENT:
			return self.type_expr(first);
		default:
			return self.expr_error("Expected a type, function or constant.");
	}
}

<*
 type_expr ::= type (initializer_list | '::' (IDENT | TYPEID))?
 Parses the type starting at token `first`.
*>
fn Expr*? Parser.type_expr(&self, sz first)
{
	self.i = first;
	uint start = self.here().start;
	TypeRef* t = alloc::new(self.a, TypeRef);
	if (!self.type(t)) return PARSE_FAILED~;
	if (self.at(LBRACE)) return self.initializer_list(start, t);
	Expr* e = self.new_expr(TYPE, start);
	e.type = t;
	self.close(e);
	if (!self.try_consume(SCOPE)) return e;
	Expr* prop = self.new_expr(TYPE_PROPERTY, start);
	prop.left = e;
	if (!self.at(IDENT) && !self.at(TYPEID)) return self.expr_error("A type property, like 'name' or 'size' was expected after '::'");
	prop.name = self.text();
	self.advance();
	return self.close(prop);
}

<*
 grouping_expr ::= '(' expr ')' | '(' type ')' expr | '(' type ')' initializer_list
*>
fn Expr*? Parser.grouping_expr(&self)
{
	uint start = self.here().start;
	self.advance();
	Expr* inner = self.expr()!;
	self.need(RPAREN)!;
	if (inner.kind == TYPE)
	{
		if (self.at(LBRACE)) return self.initializer_list(start, inner.type);
		if (starts_expr(self.kind()))
		{
			Expr* cast = self.new_expr(CAST, start);
			cast.type = inner.type;
			cast.left = self.precedence(PREC_CALL)!;
			return self.close(cast);
		}
	}
	Expr* e = self.new_expr(GROUP, start);
	e.left = inner;
	return self.close(e);
}

<*
 initializer_list ::= '{' (initializer (',' initializer)* ','?)? '}'
 initializer ::= designator_path ('=' expr)? | expr
 designator_path ::= ('[' expr ('..' expr)? ']' | '.' primary_expr)+

 `type` is set for a compound literal, whose span starts at `start`.
*>
fn Expr*? Parser.initializer_list(&self, uint start, TypeRef* type)
{
	Expr* list = self.new_expr(INITIALIZER, start);
	list.type = type;
	self.need(LBRACE)!;
	while (!self.try_consume(RBRACE))
	{
		Expr* element;
		if (self.at(LBRACKET) || self.at(DOT))
		{
			element = self.new_expr(DESIGNATOR, self.here().start);
			while (true)
			{
				uint path_start = self.here().start;
				if (self.try_consume(LBRACKET))
				{
					Expr* index = self.new_expr(SUBSCRIPT, path_start);
					Expr* first = self.expr()!;
					if (self.at(DOTDOT))
					{
						Expr* range = self.new_expr(RANGE, first.span.start);
						range.op = DOTDOT;
						range.left = first;
						self.advance();
						range.right = self.expr()!;
						first = self.close(range);
					}
					index.right = first;
					self.need(RBRACKET)!;
					@add(self.a, element.list, self.close(index));
					continue;
				}
				if (self.try_consume(DOT))
				{
					Expr* field = self.new_expr(ACCESS, path_start);
					field.right = self.precedence(PREC_PRIMARY)!;
					@add(self.a, element.list, self.close(field));
					continue;
				}
				break;
			}
			if (self.try_consume(EQ)) element.right = self.expr()!;
			self.close(element);
		}
		else
		{
			element = self.expr()!;
		}
		@add(self.a, list.list, element);
		if (self.try_consume(COMMA)) continue;
		if (!self.try_consume(RBRACE)) return self.expr_error("A comma or '}' was expected here.");
		break;
	}
	return self.close(list);
}

<*
 lambda ::= FN optional_type? '(' parameters ')' attributes ('=>' expr | compound_stmt)
*>
fn Expr*? Parser.lambda(&self)
{
	sz first = self.i;
	Expr* e = self.new_expr(LAMBDA, self.here().start);
	self.advance();
	Decl* d = self.new_decl(FUNC, first, null);
	e.decl = d;
	if (!self.at(LPAREN) && !self.type(&d.type)) return PARSE_FAILED~;
	self.need(LPAREN)!;
	if (!self.parameters(d, false)) return PARSE_FAILED~;
	self.need(RPAREN)!;
	if (!self.attributes(d)) return PARSE_FAILED~;
	switch (self.kind())
	{
		case IMPLIES:
			d.body = self.short_body(true)!;
		case LBRACE:
			d.body = self.compound()!;
		default:
			return self.expr_error("Expected the beginning of a block or a short statement.");
	}
	self.finish(d);
	return self.close(e);
}

<*
 ct_call ::= (CT_DEFINED | CT_EVAL | ...) '(' (arg (',' arg)*)? ')'
 `$defined` takes declarations too.
*>
fn Expr*? Parser.ct_call(&self)
{
	Expr* e = self.new_expr(CT_CALL, self.here().start);
	e.op = self.kind();
	self.advance();
	self.need(LPAREN)!;
	while (!self.try_consume(RPAREN))
	{
		Expr* arg = e.op == CT_DEFINED ? self.decl_or_expr()! : self.expr()!;
		@add(self.a, e.list, arg);
		if (!self.try_consume(COMMA))
		{
			self.need(RPAREN)!;
			break;
		}
	}
	return self.close(e);
}

// --- Infix rules

fn Expr*? Parser.infix(&self, Expr* left)
{
	uint start = left.span.start;
	TokenKind k = self.kind();
	switch (k)
	{
		case LPAREN:
			return self.call(left);
		case LBRACKET:
			self.advance();
			Expr* e = self.new_expr(SUBSCRIPT, start);
			e.left = left;
			e.right = self.range()!;
			self.need(RBRACKET)!;
			return self.close(e);
		case DOT:
			self.advance();
			if (self.try_consume(LBRACKET))
			{
				Expr* e = self.new_expr(SUBSCRIPT, start);
				e.op = DOT;
				e.left = left;
				e.right = self.range()!;
				self.need(RBRACKET)!;
				return self.close(e);
			}
			Expr* e = self.new_expr(ACCESS, start);
			e.left = left;
			e.right = self.precedence(PREC_PRIMARY)!;
			return self.close(e);
		case LBRACE:
			self.advance();
			Expr* e = self.new_expr(GENERIC, start);
			e.left = left;
			while (!self.try_consume(RBRACE))
			{
				@add(self.a, e.list, self.expr()!);
				if (!self.try_consume(COMMA))
				{
					self.need(RBRACE)!;
					break;
				}
			}
			return self.close(e);
		case PLUSPLUS:
		case MINUSMINUS:
		case BANG:
		case BANGBANG:
		case BIT_NOT:
			self.advance();
			Expr* e = self.new_expr(POST_UNARY, start);
			e.op = k;
			e.left = left;
			return self.close(e);
		case QUESTION:
		case CT_TERNARY:
			self.advance();
			Expr* e = self.new_expr(TERNARY, start);
			e.op = k;
			e.left = left;
			e.right = self.expr()!;
			self.need(COLON)!;
			e.third = self.precedence(PREC_TERNARY)!;
			return self.close(e);
		case ELVIS:
			self.advance();
			Expr* e = self.new_expr(TERNARY, start);
			e.op = k;
			e.left = left;
			e.third = self.precedence(PREC_ORELSE)!;
			return self.close(e);
		default:
			// Binary operators; assignments are right associative.
			int prec = infix_precedence(k);
			self.advance();
			Expr* e = self.new_expr(BINARY, start);
			e.op = k;
			e.left = left;
			e.right = self.precedence(prec == PREC_ASSIGNMENT || k == QUESTQUEST ? prec : prec + 1)!;
			return self.close(e);
	}
}

<*
 range ::= range_end? ('..' | ':') range_end? | range_end
 range_end ::= '^'? expr
*>
fn Expr*? Parser.range(&self)
{
	uint start = self.here().start;
	Expr* left;
	if (!self.at(DOTDOT) && !self.at(COLON)) left = self.range_end()!;
	if (!self.at(DOTDOT) && !self.at(COLON)) return left;
	Expr* e = self.new_expr(RANGE, start);
	e.op = self.kind();
	e.left = left;
	self.advance();
	if (self.at(BIT_XOR) || starts_expr(self.kind()))
	{
		e.right = self.range_end()!;
	}
	else if (e.op == COLON)
	{
		return self.expr_error("Length-ranges using ':' may not elide the length.");
	}
	return self.close(e);
}

fn Expr*? Parser.range_end(&self)
{
	if (!self.at(BIT_XOR)) return self.expr();
	Expr* e = self.new_expr(UNARY, self.here().start);
	e.op = BIT_XOR;
	self.advance();
	e.left = self.expr()!;
	return self.close(e);
}

fn bool is_param_name(TokenKind k) @inline => k == IDENT || k == CT_IDENT || k == HASH_IDENT || k == CT_TYPE_IDENT;

<*
 call ::= '(' args? (';' parameters)? ')' call_attributes compound_stmt?
 arg ::= param_name ':' expr | $eval(...) ':' expr | expr
*>
fn Expr*? Parser.call(&self, Expr* left)
{
	Expr* e = self.new_expr(CALL, left.span.start);
	e.left = left;
	self.advance();
	if (!self.at(RPAREN) && !self.at(EOS))
	{
		while (true)
		{
			Expr* arg;
			uint arg_start = self.here().start;
			if (self.peek() == COLON && is_param_name(self.kind()))
			{
				arg = self.new_expr(NAMED_ARG, arg_start);
				arg.name = self.text();
				self.advance();
				self.advance();
				arg.right = self.expr()!;
				self.close(arg);
			}
			else
			{
				arg = self.expr()!;
				if (arg.kind == CT_CALL && arg.op == CT_EVAL && self.try_consume(COLON))
				{
					Expr* named = self.new_expr(NAMED_ARG, arg_start);
					named.left = arg;
					named.right = self.expr()!;
					arg = self.close(named);
				}
			}
			@add(self.a, e.list, arg);
			if (!self.try_consume(COMMA) || self.at(RPAREN)) break;
		}
	}
	if (self.try_consume(EOS))
	{
		switch (self.kind())
		{
			case CONST_IDENT:
			case IDENT:
			case HASH_IDENT:
			case CT_IDENT:
			case CT_CONST_IDENT:
				break;
			default:
				if (!self.is_typelike()) return self.expr_error_last("Expected an ending ')'. Did you forget a ')' before this ';'?");
		}
		Decl* body_params = self.new_decl(BODY_PARAM, self.i, null);
		if (!self.parameters(body_params, true)) return PARSE_FAILED~;
		self.finish(body_params);
		e.decl = body_params;
	}
	if (!self.try_consume(RPAREN)) return self.expr_error_last("Expected the ending ')' here.");
	while (self.at(AT_IDENT))
	{
		switch (self.text())
		{
			case "@pure":
			case "@inline":
			case "@noinline":
				self.advance();
			default:
				return self.expr_error("Only '@pure', '@inline' and '@noinline' are valid attributes for calls.");
		}
	}
	self.close(e);
	if (self.at(LBRACE))
	{
		e.body = self.compound()!;
	}
	else if (e.decl)
	{
		return self.expr_error("Expected a macro body here.");
	}
	return e;
}

// --- Conditions and declarations in expressions

<*
 decl_or_expr ::= var_decl | type local_decl_after_type | expr
*>
fn Expr*? Parser.decl_or_expr(&self)
{
	uint start = self.here().start;
	if (self.at(VAR))
	{
		Expr* e = self.new_expr(DECL, start);
		e.decl = self.var_decl()!;
		return self.close(e);
	}
	Expr* e = self.expr()!;
	if (e.kind != TYPE) return e;
	switch (self.kind())
	{
		case RPAREN:
		case RBRACKET:
		case RBRACE:
		case RVEC:
			return e;
		default:
			Expr* decl = self.new_expr(DECL, start);
			decl.decl = self.local_decl_after_type(e.type, start)!;
			return self.close(decl);
	}
}

<*
 cond ::= (decl_or_expr ',')* (decl_or_expr | try_unwrap_chain | catch_unwrap)
 A single condition is returned as is, several as a LIST.
*>
fn Expr*? Parser.cond(&self)
{
	Expr* list = self.new_expr(LIST, self.here().start);
	while (true)
	{
		if (self.at(TRY))
		{
			@add(self.a, list.list, self.try_chain()!);
			if (self.at(COMMA)) return self.expr_error("The 'try' must be placed last, can you change it?");
			break;
		}
		if (self.at(CATCH))
		{
			@add(self.a, list.list, self.catch_unwrap()!);
			if (self.at(COMMA)) return self.expr_error("The 'catch' must be placed last, can you change it?");
			break;
		}
		@add(self.a, list.list, self.decl_or_expr()!);
		if (!self.try_consume(COMMA)) break;
	}
	if (list.list.len() == 1) return list.list[0];
	return self.close(list);
}

<*
 Comma separated declarations or expressions (for initializers and increments).
 A single one is returned as is, several as a LIST.
*>
fn Expr*? Parser.expr_list(&self, bool ct)
{
	Expr* list = self.new_expr(LIST, self.here().start);
	while (true)
	{
		Expr* e;
		if (ct && self.at(VAR))
		{
			e = self.new_expr(DECL, self.here().start);
			e.decl = self.var_decl()!;
			self.close(e);
		}
		else
		{
			e = self.decl_or_expr()!;
		}
		@add(self.a, list.list, e);
		if (!self.try_consume(COMMA)) break;
	}
	if (list.list.len() == 1) return list.list[0];
	return self.close(list);
}

fn Expr*? Parser.try_chain_operand(&self) => self.precedence(PREC_RELATIONAL);

<*
 try_unwrap_chain ::= try_unwrap ('&&' (try_unwrap | relational_expr))*
 The chain becomes a left associative `&&` BINARY.
*>
fn Expr*? Parser.try_chain(&self)
{
	Expr* left = self.try_unwrap()!;
	while (self.at(AND))
	{
		self.advance();
		Expr* e = self.new_expr(BINARY, left.span.start);
		e.op = AND;
		e.left = left;
		e.right = self.at(TRY) ? self.try_unwrap()! : self.try_chain_operand()!;
		left = self.close(e);
	}
	return left;
}

<*
 Declares the variable of `try type? name = init` or `catch type? name = ...`.
*>
fn Decl*? Parser.unwrap_decl(&self, Expr* type, Expr* variable)
{
	if (variable.kind != IDENT || variable.path.len)
	{
		self.ast.errors.push({ variable.span.start, variable.span.len, "A new variable was expected." });
		return PARSE_FAILED~;
	}
	Decl* d = alloc::new(self.a, Decl);
	d.kind = VAR;
	d.name = variable.name;
	d.name_span = variable.span;
	d.span = type ? { type.span.start, variable.span.end() - type.span.start } : variable.span;
	if (type) d.type = *type.type;
	return d;
}

<*
 try_unwrap ::= TRY ((type? IDENT '=' relational_expr) | relational_expr)
*>
fn Expr*? Parser.try_unwrap(&self)
{
	Expr* e = self.new_expr(TRY, self.here().start);
	self.advance();
	Expr* lhs = self.try_chain_operand()!;
	Expr* type;
	if (lhs.kind == TYPE)
	{
		type = lhs;
		lhs = self.try_chain_operand()!;
		if (lhs.kind != IDENT) return self.expr_error("A new variable was expected.");
	}
	if (self.try_consume(EQ))
	{
		e.decl = self.unwrap_decl(type, lhs)!;
		e.decl.init = self.try_chain_operand()!;
		self.finish(e.decl);
	}
	else
	{
		e.left = lhs;
	}
	return self.close(e);
}

<*
 catch_unwrap ::= CATCH ((type? IDENT '=' catch_chain) | catch_chain)
 catch_chain ::= relational_expr (',' relational_expr)*
*>
fn Expr*? Parser.catch_unwrap(&self)
{
	Expr* e = self.new_expr(CATCH, self.here().start);
	self.advance();
	Expr* first = self.try_chain_operand()!;
	if (!self.at(COMMA))
	{
		Expr* type;
		if (first.kind == TYPE)
		{
			type = first;
			first = self.try_chain_operand()!;
		}
		if (self.try_consume(EQ))
		{
			e.decl = self.unwrap_decl(type, first)!;
			first = self.try_chain_operand()!;
		}
		else if (type)
		{
			return self.expr_error("Expected a '=' here.");
		}
	}
	@add(self.a, e.list, first);
	while (self.try_consume(COMMA)) @add(self.a, e.list, self.try_chain_operand()!);
	if (e.decl) self.finish(e.decl);
	return self.close(e);
}
