module ccu::syntax;
import std::collections::list;

<*
 Doc contract parser, following c3c's parse_contracts in src/compiler/parse_global.c.
 Unlike c3c, an error only ends its contract line: the following lines and the
 declaration after the contract are still parsed.
*>
fn Doc* Parser.doc(&self)
{
	Doc* doc = alloc::new(self.a, Doc);
	sz first = self.i;
	Span start = self.here();
	doc.text = { start.start + 2, start.len - 2 };
	self.advance();
	bool has_return = false;
	while (!self.at(DOCS_END))
	{
		if (self.at(EOF))
		{
			self.error("The doc comment is missing its closing '*>'.");
			break;
		}
		if (self.try_consume(DOCS_EOL)) continue;
		if (!self.at(AT_IDENT))
		{
			self.error("Expected a directive starting with '@' here, like @param or @require.");
			self.skip_doc_line();
			continue;
		}
		String name = self.text();
		sz line_first = self.i;
		sz line_end = self.i;
		while (!contains({ DOCS_EOL, DOCS_END, EOF }, self.toks[line_end].kind)) line_end++;
		sz errors_before = self.ast.errors.len();
		self.advance();
		sz rest_first = self.i;
		bool ok = true;
		switch (name)
		{
			case "@param":
				DocParam p;
				ok = self.doc_param(&p);
				if (!ok) self.recover_doc_line(line_end, errors_before);
				p.span = self.since(line_first);
				@add(self.a, doc.params, p);
			case "@require":
			case "@ensure":
				bool is_require = name == "@require";
				DocContract c;
				ok = self.doc_contract(&c, is_require);
				if (!ok) self.recover_doc_line(line_end, errors_before);
				c.span = self.since(rest_first);
				if (is_require)
				{
					@add(self.a, doc.requires, c);
				}
				else
				{
					@add(self.a, doc.ensures, c);
				}
			case "@return":
				if (self.try_consume(QUESTION))
				{
					ok = self.doc_faults(doc);
					break;
				}
				if (has_return)
				{
					ok = self.error("Only one `@return` directive is allowed per contract.");
					break;
				}
				has_return = true;
				self.doc_strings();
				doc.returns = self.since(rest_first);
			case "@pure":
				if (doc.pure)
				{
					self.error_at(line_first, "Multiple '@pure' declarations, please remove one.");
					ok = false;
					break;
				}
				doc.pure = true;
				self.doc_strings();
			case "@deprecated":
				if (doc.deprecated)
				{
					ok = self.error("Only one `@deprecated` directive is allowed per contract.");
					break;
				}
				doc.deprecated = true;
				self.doc_strings();
			default:
				self.doc_strings();
				if (!self.at_doc_line_end())
				{
					ok = self.error(string::format(self.a, "Expected a string description for the custom contract '%s'.", name));
				}
		}
		if (ok && !self.at_doc_line_end()) ok = self.error("Expected the end of the contract here.");
		if (!ok) self.recover_doc_line(line_end, errors_before);
	}
	self.advance();
	doc.span = self.since(first);
	return doc;
}

fn bool Parser.at_doc_line_end(&self) @inline => self.at(DOCS_EOL) || self.at(DOCS_END) || self.at(EOF);

fn void Parser.error_at(&self, sz tok, String message)
{
	Token t = self.toks[tok];
	self.ast.errors.push({ t.start, t.len, message });
}

<*
 After an error in a contract line: keeps only its first error, and returns to the
 line end if the expression parser went past it (a lambda body can run past the contract end).
*>
fn void Parser.recover_doc_line(&self, sz line_end, sz errors_before)
{
	while (self.ast.errors.len() > errors_before + 1) self.ast.errors.remove_last();
	if (self.i > line_end) self.i = line_end;
	self.skip_doc_line();
}

<*
 Skips to the end of the contract line; a following line that starts with a string or ':' continues it.
*>
fn void Parser.skip_doc_line(&self)
{
	while (true)
	{
		while (!self.at_doc_line_end()) self.advance();
		if (!self.at(DOCS_EOL)) return;
		TokenKind next = self.peek();
		if (next != STRING && next != COLON) return;
		self.advance();
	}
}

<*
 Adjacent strings, which may continue on the following lines (c3c's parse_joined_strings).
 @return "Their span, len 0 if there is no string"
*>
fn Span Parser.doc_strings(&self)
{
	if (self.at(DOCS_EOL) && self.peek() == STRING) self.advance();
	if (!self.at(STRING)) return { self.here().start, 0 };
	sz first = self.i;
	while (true)
	{
		while (self.at(STRING)) self.advance();
		if (!self.at(DOCS_EOL) || self.peek() != STRING) break;
		self.advance();
	}
	return self.since(first);
}

<*
 The ':' before a description, possibly at the start of the next line (c3c's parse_docs_to_comment).
*>
fn bool Parser.doc_colon(&self)
{
	if (self.try_consume(COLON)) return true;
	if (!self.at(DOCS_EOL) || self.peek() != COLON) return false;
	self.advance();
	self.advance();
	return true;
}

<*
 The description after ':'.
 @return "False after reporting a missing string"
*>
fn bool Parser.doc_description(&self, Span* out)
{
	*out = self.doc_strings();
	if (out.len) return true;
	self.error_at(self.i - 1, "Expected a string after ':'");
	return false;
}

<*
 contract_param_name ::= IDENT | CT_IDENT | CT_TYPE_IDENT | HASH_IDENT | '...'
*>
fn bool Parser.doc_param_name(&self, String* name)
{
	switch (self.kind())
	{
		case IDENT:
		case CT_IDENT:
		case CT_TYPE_IDENT:
		case HASH_IDENT:
			*name = self.text();
			self.advance();
			return true;
		case ELLIPSIS:
			*name = "";
			self.advance();
			return true;
		case TYPE_IDENT:
		case CT_CONST_IDENT:
		case CONST_IDENT:
			return self.error("This is not a valid parameter name.");
		default:
			return self.error("Expected a parameter name here.");
	}
}

<*
 param_contract ::= '@param' ('[' '&'? IDENT ']')? contract_param_name (':' STRING+)?
 The IDENT is one of in, out, inout, own, init and drop.
*>
fn bool Parser.doc_param(&self, DocParam* p)
{
	if (self.try_consume(LBRACKET))
	{
		p.by_ref = self.try_consume(AMP);
		String modifier = self.at(IDENT) ? self.text() : "";
		if (modifier.len) self.advance();
		switch (modifier)
		{
			case "in": p.modifier = IN;
			case "out": p.modifier = OUT;
			case "inout": p.modifier = INOUT;
			case "own": p.modifier = OWN;
			case "init": p.modifier = INIT;
			case "drop": p.modifier = DROP;
			default:
				self.error_at(self.i - 1, "'in', 'out', 'inout', 'init', 'drop' or 'own' was expected.");
				return false;
		}
		if (catch self.need(RBRACKET)) return false;
	}
	sz name_first = self.i;
	if (!self.doc_param_name(&p.name)) return false;
	p.name_span = self.since(name_first);
	if (self.doc_colon()) return self.doc_description(&p.description);
	if (self.at(STRING))
	{
		p.description = self.doc_strings();
		self.ast.errors.push({ p.name_span.start, p.name_span.len, "Expected a ':' before the description." });
		return false;
	}
	if (self.at_doc_line_end()) return true;
	if (self.at(IDENT) || self.at(TYPE_IDENT))
	{
		return self.error("A string containing the parameter description was expected, did you forget enclosing the description in \"\" or ``?");
	}
	return self.error("A string containing the description was expected after the parameter name.");
}

<*
 contract ::= ('[' contract_param_name ']')? expression_list (':' STRING+)?
 The `[name]` is only allowed after @require. In @ensure, `return` lexes as an IDENT.
*>
fn bool Parser.doc_contract(&self, DocContract* c, bool is_require)
{
	if (is_require && self.try_consume(LBRACKET))
	{
		if (!self.doc_param_name(&c.param)) return false;
		if (catch self.need(RBRACKET)) return false;
	}
	uint start = self.here().start;
	while (true)
	{
		Expr*? e = self.decl_or_expr();
		if (catch e) return false;
		if (e.kind == DECL) return self.error("This looks like a declaration, which isn't allowed here.");
		@add(self.a, c.exprs, e);
		if (!self.try_consume(COMMA)) break;
	}
	if (self.doc_colon()) return self.doc_description(&c.message);
	if (self.at(STRING))
	{
		c.message = self.doc_strings();
		self.ast.errors.push({ start, self.prev_end() - start, "Expected a ':' before the description." });
		return false;
	}
	return true;
}

<*
 '@return' '?' expr (',' expr)* (':' STRING+)?
*>
fn bool Parser.doc_faults(&self, Doc* doc)
{
	while (true)
	{
		Expr*? e = self.expr();
		if (catch e) return false;
		@add(self.a, doc.faults, e);
		if (!self.try_consume(COMMA)) break;
	}
	if (self.at(STRING)) return self.error("You need to use ':' before the description.");
	if (self.doc_colon()) self.doc_strings();
	return true;
}
