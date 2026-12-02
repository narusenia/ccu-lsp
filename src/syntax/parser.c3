module csq::syntax;
import std::collections::list;

<*
 Declaration-level parser, following c3c's src/compiler/parse_global.c.

 Function bodies, initializers and other expressions are not parsed yet:
 they are skipped by matching brackets and kept as a `Span` (`Decl.value`).
 After an error the parser skips to the next declaration keyword at the start
 of a line (c3c's recover_top_level), so later declarations are kept.
*>
struct Parser @private
{
	Ast* ast;
	Allocator a;
	Token[] toks;   // without INVALID tokens: the lexer already reported them
	sz i;
}

<*
 Parses `src` into a new heap-allocated Ast. Free it with `Ast.free()`.

 @require src.len < uint::max : "Offsets are 32-bit"
*>
fn Ast* parse(String src)
{
	Ast* ast = mem::new(Ast);
	ast.arena.init(mem, 16 * 1024);
	Allocator a = &ast.arena;
	ast.src = src.copy(a);
	ast.lexed = lex(a, ast.src);
	ast.decls.init(a);
	ast.errors.init(a);
	ast.errors.add_all(&ast.lexed.errors);
	List{Token} toks;
	toks.init(a, ast.lexed.tokens.len());
	foreach (t : ast.lexed.tokens)
	{
		if (t.kind != INVALID) toks.push(t);
	}
	Parser p = { .ast = ast, .a = a, .toks = toks.array_view() };
	while (p.kind() != EOF)
	{
		sz start = p.i;
		if (!p.top_level()) p.recover(start);
	}
	return ast;
}

// --- Token access

fn TokenKind Parser.kind(&self) @inline => self.toks[self.i].kind;

fn TokenKind Parser.peek(&self, sz ahead = 1) @inline
{
	sz j = self.i + ahead;
	return j < self.toks.len ? self.toks[j].kind : EOF;
}

fn bool Parser.at(&self, TokenKind kind) @inline => self.kind() == kind;

fn String Parser.text(&self) @inline
{
	Token t = self.toks[self.i];
	return self.ast.src[t.start:t.len];
}

fn void Parser.advance(&self) @inline
{
	if (self.kind() != EOF) self.i++;
}

fn bool Parser.try_consume(&self, TokenKind kind) @inline
{
	if (!self.at(kind)) return false;
	self.advance();
	return true;
}

fn Span Parser.here(&self) @inline
{
	Token t = self.toks[self.i];
	return { t.start, t.len };
}

<*
 The span from the start of token `first` to the end of the previous token.
*>
fn Span Parser.since(&self, sz first)
{
	uint start = self.toks[first].start;
	if (self.i <= first) return { start, 0 };
	Token last = self.toks[self.i - 1];
	return { start, last.start + last.len - start };
}

fn bool Parser.at_line_start(&self) @inline
{
	uint start = self.toks[self.i].start;
	return start == 0 || self.ast.src[start - 1] == '\n';
}

fn bool is_type_keyword(TokenKind k) @inline => k >= VOID && k <= UNTYPEDLIST;
// c3c's token_is_keyword: the keywords from `alias` to `while`.
fn bool is_keyword(TokenKind k) @inline => k >= ALIAS && k <= WHILE;

// --- Errors and recovery

<*
 Reports an error at the current token (at the end of the previous one when at EOF).
 @return "Always false, to be returned by the failing parse function"
*>
fn bool Parser.error(&self, String message)
{
	Span s = self.here();
	if (self.at(EOF) && self.i > 0)
	{
		Token last = self.toks[self.i - 1];
		s = { last.start + last.len, 0 };
	}
	self.ast.errors.push({ s.start, s.len, message });
	return false;
}

fn bool Parser.expect(&self, TokenKind kind, String message)
{
	if (self.try_consume(kind)) return true;
	return self.error(message);
}

fn bool Parser.expect_eos(&self) => self.expect(EOS, "Expected ';'");

<*
 Keywords that start a declaration anywhere (c3c's recover_top_level).
*>
fn bool starts_decl(TokenKind k) @inline
{
	switch (k)
	{
		case IMPORT:
		case EXTERN:
		case ENUM:
		case ALIAS:
		case TYPEDEF:
		case ATTRDEF:
		case ATTRMACRO:
		case FAULTDEF:
			return true;
		default:
			return false;
	}
}

<*
 Tokens that start a declaration when in the first column.
*>
fn bool starts_decl_in_first_column(TokenKind k) @inline
{
	switch (k)
	{
		case CONST:
		case ASM:
		case CT_ASSERT:
		case CT_ERROR:
		case DOCS_START:
		case CT_IDENT:
		case CT_IF:
		case CT_FOR:
		case CT_SWITCH:
		case FN:
		case MACRO:
		case STRUCT:
		case UNION:
		case BITSTRUCT:
		case INTERFACE:
		case CONSTSET:
		case MODULE:
		case STATIC:
		case TYPE_IDENT:
		case CT_TYPE_IDENT:
		case CT_TYPEOF:
		case CT_TYPEFROM:
			return true;
		default:
			return is_type_keyword(k);
	}
}

<*
 Skips to the next declaration start; stays put if the failed declaration
 already stopped at one (an unclosed body before `fn` in the first column).
*>
fn void Parser.recover(&self, sz start)
{
	if (self.i == start) self.advance();
	while (!self.at(EOF))
	{
		TokenKind k = self.kind();
		if (starts_decl(k)) return;
		if (starts_decl_in_first_column(k) && self.at_line_start()) return;
		self.advance();
	}
}

<*
 A keyword in the first column inside a body means its closing bracket is missing.
*>
fn bool Parser.at_unclosed_body_end(&self)
{
	switch (self.kind())
	{
		case FN:
		case MACRO:
		case STRUCT:
		case UNION:
		case BITSTRUCT:
		case INTERFACE:
		case ENUM:
		case CONSTSET:
		case FAULTDEF:
		case MODULE:
		case IMPORT:
		case ALIAS:
		case TYPEDEF:
		case ATTRDEF:
		case ATTRMACRO:
		case EXTERN:
			return self.at_line_start();
		default:
			return false;
	}
}

fn int bracket_depth(TokenKind k) @inline
{
	switch (k)
	{
		case LPAREN:
		case LBRACKET:
		case LBRACE:
		case LVEC:
			return 1;
		case RPAREN:
		case RBRACKET:
		case RBRACE:
		case RVEC:
			return -1;
		default:
			return 0;
	}
}

<*
 Skips a bracketed group starting at the current opening bracket.
 @return "The span of the group, including the brackets"
*>
fn Span? Parser.skip_group(&self)
{
	sz first = self.i;
	int depth = 0;
	do
	{
		if (self.at(EOF) || (self.i > first && self.at_unclosed_body_end()))
		{
			Token open = self.toks[first];
			self.ast.errors.push({ open.start, open.len, "This bracket is never closed." });
			return PARSE_FAILED~;
		}
		depth += bracket_depth(self.kind());
		self.advance();
	}
	while (depth > 0);
	return self.since(first);
}

excuse PARSE_FAILED;

fn bool contains(TokenKind[] kinds, TokenKind k) @inline
{
	foreach (e : kinds) if (e == k) return true;
	return false;
}

<*
 Skips an unparsed expression up to (not including) one of `ends` outside brackets.
 With `trailing_body`, a call followed by a `{ ... }` body (`@pool() { ... }`) also ends it.
 @return "The span of the expression; an empty one is an error"
*>
fn Span? Parser.skip_expr(&self, TokenKind[] ends, bool trailing_body = false)
{
	sz first = self.i;
	while (true)
	{
		TokenKind k = self.kind();
		if (contains(ends, k) || k == EOF || self.at_unclosed_body_end()) break;
		if (bracket_depth(k) > 0)
		{
			bool is_body = trailing_body && k == LBRACE && self.i > first && self.toks[self.i - 1].kind == RPAREN;
			self.skip_group()!;
			if (is_body) break;
			continue;
		}
		if (bracket_depth(k) < 0) break;
		self.advance();
	}
	if (self.i == first)
	{
		self.error("Expected an expression.");
		return PARSE_FAILED~;
	}
	return self.since(first);
}

// --- Building

macro @add(Allocator a, #list, value)
{
	if (!#list.allocator) #list.init(a, 4);
	#list.push(value);
}

fn Decl* Parser.new_decl(&self, DeclKind kind, sz first, Doc* doc)
{
	Decl* d = alloc::new(self.a, Decl);
	d.kind = kind;
	d.doc = doc;
	d.span = doc ? doc.span : self.since(first);
	return d;
}

fn void Parser.set_name(&self, Decl* d) @inline
{
	d.name = self.text();
	d.name_span = self.here();
}

<*
 Extends `d.span` to the previous token.
*>
fn void Parser.finish(&self, Decl* d) @inline
{
	Token last = self.toks[self.i > 0 ? self.i - 1 : 0];
	uint end = last.start + last.len;
	if (end > d.span.start) d.span.len = end - d.span.start;
}

// --- Top level

fn bool Parser.top_level(&self)
{
	sz first = self.i;
	Doc* doc = null;
	if (self.at(DOCS_START))
	{
		doc = self.doc();
		if (self.at(DOCS_START))
		{
			return self.error("Multiple doc-comment blocks are not allowed. You can try combining them into a single '<* ... *>'.");
		}
	}
	switch (self.kind())
	{
		case EXTERN:
			self.advance();
			switch (self.kind())
			{
				case FN:
					return self.func(first, doc, true);
				case CONST:
					return self.const_decl(first, doc, true);
				case IDENT:
				case TLOCAL:
					return self.global(first, doc, true);
				default:
					if (self.is_typelike()) return self.global(first, doc, true);
					return self.error("Expected 'extern' to be followed by a function, constant or global variable.");
			}
		case MODULE:
			return self.module_decl(first, doc);
		case ALIAS:
			return self.alias_decl(first, doc);
		case ATTRDEF:
		case ATTRMACRO:
			return self.attrdef_decl(first, doc);
		case FN:
			return self.func(first, doc, false);
		case MACRO:
			return self.macro_decl(first, doc);
		case CT_ASSERT:
		case CT_ERROR:
		case CT_ECHO:
		case CT_INCLUDE:
		case CT_EXPAND:
		case CT_EXEC:
			if (doc) return self.error("Contracts are only used for modules, functions and macros.");
			return self.ct_directive(first);
		case IMPORT:
			if (doc) return self.error("Contracts are only used for modules, functions and macros.");
			return self.import_decl(first);
		case BITSTRUCT:
			return self.bitstruct_decl(first, doc);
		case INTERFACE:
			return self.interface_decl(first, doc);
		case TYPEDEF:
			return self.typedef_decl(first, doc);
		case CONST:
			return self.const_decl(first, doc, false);
		case STRUCT:
		case UNION:
			return self.struct_decl(first, doc);
		case ENUM:
		case CONSTDEF:
		case CONSTSET:
			return self.enum_decl(first, doc);
		case FAULTDEF:
			return self.faults(first, doc, false);
		case IDENT:
			if (self.text() == "excuse") return self.faults(first, doc, true);
			return self.global(first, doc, false);
		case TLOCAL:
			return self.global(first, doc, false);
		case EOF:
			return self.error("Expected a top level declaration.");
		case STATIC:
			return self.error("'static' is only used with local variable declarations.");
		case EOS:
			return self.error("';' wasn't expected here, try removing it.");
		default:
			if (self.is_typelike()) return self.global(first, doc, false);
			return self.error("Expected the start of a global declaration here.");
	}
}

fn bool Parser.is_typelike(&self) @inline
{
	switch (self.kind())
	{
		case TYPE_IDENT:
		case CT_TYPE_IDENT:
		case CT_TYPEOF:
		case CT_TYPEFROM:
			return true;
		default:
			return is_type_keyword(self.kind());
	}
}

<*
 module_path ::= IDENT ('::' IDENT)*
*>
fn bool Parser.module_path(&self, Decl* d)
{
	sz first = self.i;
	while (true)
	{
		if (!self.try_consume(IDENT))
		{
			if (is_keyword(self.kind())) return self.error("The module path cannot contain a reserved keyword, try another name.");
			if (self.at(TYPE_IDENT) || self.at(CONST_IDENT))
			{
				return self.error("The elements of a module path must consist of only lower case letters, 0-9 and '_'.");
			}
			return self.error("Each '::' must be followed by a regular lower case sub module name.");
		}
		if (!self.try_consume(SCOPE)) break;
	}
	d.name_span = self.since(first);
	d.name = self.ast.text(d.name_span);
	return true;
}

fn bool Parser.module_decl(&self, sz first, Doc* doc)
{
	self.advance();
	Decl* d = self.new_decl(MODULE, first, doc);
	self.ast.decls.push(d);
	if (self.at(STRING)) return self.error("'module' should be followed by a plain identifier, not a string. Did you accidentally put the module name between \"\"?");
	if (!self.at(IDENT)) return self.error("'module' should be followed by a module name.");
	if (!self.module_path(d)) return false;
	if (!self.generic_params(d)) return false;
	if (!self.attributes(d)) return false;
	self.finish(d);
	return self.expect_eos();
}

fn bool Parser.import_decl(&self, sz first)
{
	self.advance();
	while (true)
	{
		if (!self.at(IDENT))
		{
			if (self.at(STRING)) return self.error("An import should be followed by a plain identifier, not a string. Did you accidentally put the module name between \"\"?");
			return self.error("Import statement should be followed by the name of the module to import.");
		}
		Decl* d = self.new_decl(IMPORT, self.i, null);
		self.ast.decls.push(d);
		if (!self.module_path(d)) return false;
		if (!self.attributes(d)) return false;
		self.finish(d);
		if (!self.try_consume(COMMA)) break;
	}
	return self.expect_eos();
}

fn bool Parser.ct_directive(&self, sz first)
{
	Decl* d = self.new_decl(CT_DIRECTIVE, first, null);
	self.ast.decls.push(d);
	self.advance();
	if (catch self.skip_expr({ EOS })) return false;
	self.finish(d);
	return self.expect_eos();
}

// --- Types

<*
 type ::= base_type ('*' | '[' expr? ']' | '[<' expr '>]' | generic_args)* '?'?
*>
fn bool Parser.type(&self, TypeRef* out, bool allow_generic = true, bool allow_optional = true)
{
	sz first = self.i;
	*out = {};
	switch (self.kind())
	{
		case CT_TYPEOF:
		case CT_TYPEFROM:
			self.advance();
			if (!self.at(LPAREN)) return self.error("Expected '('.");
			if (catch self.skip_group()) return false;
		default:
			sz path_first = self.i;
			while (self.at(IDENT) && self.peek() == SCOPE)
			{
				self.advance();
				self.advance();
			}
			if (self.i > path_first)
			{
				Token last = self.toks[self.i - 2];
				out.path = self.ast.src[self.toks[path_first].start : last.start + last.len - self.toks[path_first].start];
				if (!self.at(TYPE_IDENT)) return self.type_name_error();
			}
			else if (!self.at(TYPE_IDENT) && !self.at(CT_TYPE_IDENT) && !is_type_keyword(self.kind()))
			{
				return self.type_name_error();
			}
			out.name = self.text();
			self.advance();
	}
	while (true)
	{
		switch (self.kind())
		{
			case STAR:
				self.advance();
				continue;
			case LBRACKET:
				if (catch self.skip_group()) return false;
				continue;
			case LVEC:
				if (catch self.skip_group()) return false;
				if (self.at(AT_IDENT) && self.text() == "@simd") self.advance();
				continue;
			case LBRACE:
				if (!allow_generic) break;
				if (catch self.skip_group()) return false;
				continue;
			default:
				break;
		}
		break;
	}
	if (allow_optional && self.try_consume(QUESTION)) out.optional = true;
	out.span = self.since(first);
	return true;
}

fn bool Parser.type_name_error(&self)
{
	if (self.at(IDENT))
	{
		if (self.peek() == IDENT) return self.error("The name of a type must start with uppercase and contain at least one lowercase letter.");
		return self.error("A type name was expected, but this looks a variable or function name (as it doesn't start with an uppercase letter).");
	}
	if (self.at(TYPE_IDENT)) return self.error("A type name was expected here.");
	return self.error("A type name was expected here.");
}

<*
 interface_impls ::= '(' (type (',' type)* ','?)? ')'
*>
fn bool Parser.interface_impls(&self, Decl* d)
{
	if (!self.try_consume(LPAREN)) return true;
	while (!self.try_consume(RPAREN))
	{
		TypeRef t;
		if (!self.type(&t, allow_optional: false)) return false;
		@add(self.a, d.interfaces, t);
		if (!self.try_consume(COMMA)) return self.expect(RPAREN, "Expected ')'.");
	}
	return true;
}

// --- Attributes and generic parameters

<*
 generic_params ::= '<' (TYPE_IDENT | CONST_IDENT) (',' ...)* '>'
*>
fn bool Parser.generic_params(&self, Decl* d)
{
	if (!self.try_consume(LESS)) return true;
	if (self.at(GREATER)) return self.error("The generic parameter list cannot be empty, it needs at least one element.");
	while (true)
	{
		switch (self.kind())
		{
			case TYPE_IDENT:
			case CONST_IDENT:
				@add(self.a, d.generics, self.text());
				self.advance();
			case IDENT:
				return self.error("The generic parameter must be a type or a constant.");
			case CT_IDENT:
			case CT_TYPE_IDENT:
				return self.error("The generic parameter cannot be a $-prefixed name.");
			default:
				return self.error("Only generic parameters are allowed here.");
		}
		if (!self.try_consume(COMMA)) return self.expect(GREATER, "Expected '>'.");
	}
}

<*
 Parses one attribute into `d.attrs` (visibility goes to `d.visibility`).
 @return "False when the current token does not start an attribute"
*>
fn bool? Parser.attribute(&self, Decl* d)
{
	sz first = self.i;
	while (self.at(IDENT) && self.peek() == SCOPE)
	{
		self.advance();
		self.advance();
	}
	if (!self.at(AT_IDENT) && !self.at(AT_TYPE_IDENT))
	{
		if (self.i > first)
		{
			self.error("Expected an attribute name.");
			return PARSE_FAILED~;
		}
		return false;
	}
	Attr attr = { .name = self.text() };
	self.advance();
	if (self.at(LPAREN)) attr.args = self.skip_group()!;
	attr.span = self.since(first);
	switch (attr.name)
	{
		case "@public": d.visibility = PUBLIC;
		case "@private": d.visibility = PRIVATE;
		case "@local": d.visibility = LOCAL;
		default: @add(self.a, d.attrs, attr);
	}
	return true;
}

fn bool Parser.attributes(&self, Decl* d)
{
	while (true)
	{
		bool? more = self.attribute(d);
		if (catch more) return false;
		if (!more) return true;
	}
}

<*
 Generic parameters, then attributes (c3c's parse_attributes_for_global).
*>
fn bool Parser.global_attributes(&self, Decl* d) @inline
{
	return self.generic_params(d) && self.attributes(d);
}

// --- Declarations

<*
 global ::= TLOCAL? type IDENT (',' IDENT)* attributes ('=' expr)? ';'
*>
fn bool Parser.global(&self, sz first, Doc* doc, bool is_extern)
{
	self.try_consume(TLOCAL);
	TypeRef type;
	if (!self.type(&type)) return false;
	if (self.at(CONST_IDENT)) return self.error("This looks like a constant variable, did you forget 'const'?");
	Decl* d;
	sz count;
	while (true)
	{
		d = self.new_decl(VAR, first, doc);
		d.type = type;
		d.is_extern = is_extern;
		if (!self.at(IDENT))
		{
			if (self.at(TYPE_IDENT) || self.at(CONST_IDENT)) return self.error("I expected a variable name here, but global variables need to start with lower case.");
			return self.error("The name of a global variable was expected here");
		}
		self.set_name(d);
		self.advance();
		self.ast.decls.push(d);
		count++;
		if (!self.try_consume(COMMA)) break;
	}
	if (!self.global_attributes(d)) return false;
	if (self.try_consume(EQ))
	{
		if (count > 1) return self.error("Initialization is not allowed with multiple declarations.");
		Span? value = self.skip_expr({ EOS });
		if (catch value) return false;
		d.value = value;
	}
	else if (!d.attrs.len())
	{
		if (self.at(LPAREN)) return self.error("This looks like the beginning of a function declaration but it's missing the initial `fn`. Did you forget it?");
		if (self.at(LBRACKET)) return self.error("This looks like a declaration of the format 'int foo[4]' which is c-style array declaration. In C3, you need to use something like 'int[4] foo' instead.");
	}
	self.finish(d);
	return self.expect_eos();
}

<*
 const ::= CONST type? CONST_IDENT attributes ('=' expr)? ';'   (no initializer when extern)
*>
fn bool Parser.const_decl(&self, sz first, Doc* doc, bool is_extern)
{
	self.advance();
	Decl* d = self.new_decl(CONST, first, doc);
	d.is_extern = is_extern;
	if (!self.at(CONST_IDENT) && !self.type(&d.type)) return false;
	if (!self.at(CONST_IDENT))
	{
		if (self.at(IDENT) || self.at(TYPE_IDENT)) return self.error("Names of consts must be all uppercase.");
		return self.error("A constant name was expected here, did you forget it?");
	}
	self.set_name(d);
	self.advance();
	self.ast.decls.push(d);
	if (!self.global_attributes(d)) return false;
	if (!is_extern)
	{
		if (!self.expect(EQ, "Expected '='.")) return false;
		Span? value = self.skip_expr({ EOS });
		if (catch value) return false;
		d.value = value;
	}
	self.finish(d);
	return self.expect_eos();
}

<*
 Function and macro names, with an optional return type and method receiver:
 fn_header ::= optional_type (type '.')? IDENT
 macro_header ::= (optional_type (type '.')?)? (IDENT | AT_IDENT)
*>
fn bool Parser.func_header(&self, Decl* d)
{
	bool is_macro = d.kind == MACRO;
	if (!is_macro || !self.at_macro_name())
	{
		if (is_macro && is_keyword(self.kind()) && self.peek() == LPAREN)
		{
			return self.error("This is a reserved keyword and can't be used as a macro name.");
		}
		if (!self.type(&d.type)) return false;
		if (!self.at(DOT) && !self.at_macro_name() && !is_keyword(self.kind()))
		{
			if (!self.type(&d.parent, allow_optional: false)) return false;
		}
		if (self.try_consume(DOT))
		{
			if (!d.parent.span.len)
			{
				if (!is_macro || d.type.optional) return self.error("This looks like you are declaring a method without a return type.");
				d.parent = d.type;
				d.type = {};
			}
		}
		else if (d.parent.span.len)
		{
			return self.error("A method must start with the type, followed by '.' and the method name.");
		}
	}
	if (is_keyword(self.kind()) && self.peek() == LPAREN)
	{
		return self.error("This is a reserved keyword and can't be used as a function name.");
	}
	if (!self.at(IDENT) && !(is_macro && self.at(AT_IDENT)))
	{
		return self.error(is_macro ? "Expected a macro name here, e.g. '@someName' or 'someName'." : "Expected a function name here, e.g. 'someName'.");
	}
	self.set_name(d);
	self.advance();
	return true;
}

fn bool Parser.at_macro_name(&self) @inline
{
	return (self.at(IDENT) && self.peek() != SCOPE) || self.at(AT_IDENT);
}

<*
 A `{ ... }` body or `=> expr;`.
*>
fn bool Parser.body(&self, Decl* d)
{
	if (self.at(LBRACE))
	{
		Span? body = self.skip_group();
		if (catch body) return false;
		d.value = body;
		return true;
	}
	if (!self.at(IMPLIES)) return self.error("Expected the start of a body: '{' or '=>'.");
	sz first = self.i;
	self.advance();
	if (catch self.skip_expr({ EOS }, trailing_body: true)) return false;
	// `=> @pool() { ... }` has no ';' (c3c's parse_short_body).
	if (!self.try_consume(EOS) && self.toks[self.i - 1].kind != RBRACE) return self.expect_eos();
	d.value = self.since(first);
	return true;
}

fn bool Parser.func(&self, sz first, Doc* doc, bool is_extern)
{
	self.advance();
	Decl* d = self.new_decl(FUNC, first, doc);
	d.is_extern = is_extern;
	if (!self.func_header(d)) return false;
	self.ast.decls.push(d);
	if (!self.expect(LPAREN, "Expected '('.")) return false;
	if (!self.parameters(d, false)) return false;
	if (!self.expect(RPAREN, "Expected ')'.")) return false;
	if (!self.global_attributes(d)) return false;
	bool ok;
	if (is_extern)
	{
		if (self.at(LBRACE) || self.at(IMPLIES)) return self.error("An external function may not have a body.");
		ok = self.expect(EOS, "Expected ';' after the function declaration.");
	}
	else
	{
		ok = self.try_consume(EOS) || self.body(d);
	}
	self.finish(d);
	return ok;
}

fn bool Parser.macro_decl(&self, sz first, Doc* doc)
{
	self.advance();
	Decl* d = self.new_decl(MACRO, first, doc);
	if (!self.func_header(d)) return false;
	self.ast.decls.push(d);
	if (!self.expect(LPAREN, "Expected '('.")) return false;
	if (!self.parameters(d, true)) return false;
	if (self.try_consume(EOS))
	{
		sz body_first = self.i;
		Decl* body = self.new_decl(BODY_PARAM, body_first, null);
		if (!self.at(AT_IDENT)) return self.error("Expected an ending ')' or a block parameter on the format '@block(...).");
		self.set_name(body);
		self.advance();
		if (self.try_consume(LPAREN))
		{
			if (!self.parameters(body, true)) return false;
			if (!self.expect(RPAREN, "Expected ')'.")) return false;
		}
		self.finish(body);
		@add(self.a, d.params, body);
	}
	if (!self.expect(RPAREN, "Expected ')'.")) return false;
	if (!self.global_attributes(d)) return false;
	bool ok = self.body(d);
	self.finish(d);
	return ok;
}

fn bool Parser.next_is_typed_parameter(&self) @inline
{
	switch (self.kind())
	{
		case IDENT:
			return self.peek() == SCOPE;
		case TYPE_IDENT:
		case CT_TYPEOF:
		case CT_TYPEFROM:
			return true;
		default:
			return is_type_keyword(self.kind());
	}
}

<*
 parameter ::= type ELLIPSIS? (name ('=' expr)?)?
             | ELLIPSIS (name ('=' expr)?)?
 name ::= IDENT | CT_IDENT | HASH_IDENT | CT_TYPE_IDENT | '&' IDENT
*>
fn bool Parser.parameters(&self, Decl* owner, bool is_macro)
{
	while (!self.at(EOS) && !self.at(RPAREN))
	{
		sz first = self.i;
		Decl* d = self.new_decl(PARAM, first, null);
		d.is_vararg = self.try_consume(ELLIPSIS);
		if (!d.is_vararg && self.next_is_typed_parameter())
		{
			if (!self.type(&d.type)) return false;
			d.is_vararg = self.try_consume(ELLIPSIS);
		}
		switch (self.kind())
		{
			case IDENT:
			case CT_IDENT:
				self.set_name(d);
				self.advance();
				if (self.try_consume(ELLIPSIS))
				{
					if (d.is_vararg) return self.error("Unexpected '...' following a vararg declaration.");
					d.is_vararg = true;
				}
			case AMP:
				self.advance();
				if (!self.at(IDENT)) return self.error("Only normal variables may be passed by reference.");
				self.set_name(d);
				self.advance();
			case HASH_IDENT:
			case CT_TYPE_IDENT:
				self.set_name(d);
				self.advance();
			case COMMA:
			case EOS:
			case RPAREN:
				if (!d.type.span.len && !d.is_vararg) return self.error("Expected a parameter.");
			case CONST_IDENT:
			case CT_CONST_IDENT:
				return self.error("Parameter names may not be all uppercase.");
			default:
				if (is_keyword(self.kind())) return self.error("A keyword cannot be used as a parameter name.");
				return self.error("Expected a parameter.");
		}
		if (!self.attributes(d)) return false;
		if (d.name.len && self.try_consume(EQ))
		{
			if (self.at(ELLIPSIS))
			{
				if (!is_macro) return self.error("Only macro parameters may use '...' as default value.");
				self.advance();
			}
			else
			{
				Span? value = self.skip_expr({ COMMA, RPAREN, EOS });
				if (catch value) return false;
				d.value = value;
			}
		}
		self.finish(d);
		@add(self.a, owner.params, d);
		if (!self.try_consume(COMMA)) break;
	}
	return true;
}

<*
 typedef ::= TYPEDEF TYPE_IDENT interface_impls? attributes '=' INLINE? optional_type ';'
*>
fn bool Parser.typedef_decl(&self, sz first, Doc* doc)
{
	self.advance();
	Decl* d = self.new_decl(TYPEDEF, first, doc);
	if (!self.type_name(d, "distinct type")) return false;
	if (!self.interface_impls(d)) return false;
	if (!self.global_attributes(d)) return false;
	if (!self.expect(EQ, "Expected '='.")) return false;
	d.is_inline = self.try_consume(INLINE);
	if (self.at(FN)) return self.error("A typedef may not be a function type, use 'alias' instead.");
	if (!self.type(&d.type)) return false;
	if (!self.attributes(d)) return false;   // @align(...)
	self.finish(d);
	return self.expect_eos();
}

<*
 Consumes a TYPE_IDENT as the name of `d` and adds `d` to the declarations.
*>
fn bool Parser.type_name(&self, Decl* d, String what)
{
	if (!self.at(TYPE_IDENT))
	{
		if (self.at(IDENT) || is_keyword(self.kind())) return self.error(string::format(self.a, "Names of %ss must start with an uppercase letter.", what));
		if (self.at(CONST_IDENT)) return self.error(string::format(self.a, "Names of %ss cannot be all uppercase.", what));
		return self.error(string::format(self.a, "'%s' should be followed by the name of the %s.", what, what));
	}
	self.set_name(d);
	self.advance();
	self.ast.decls.push(d);
	return true;
}

fn bool Parser.struct_decl(&self, sz first, Doc* doc)
{
	bool is_union = self.at(UNION);
	self.advance();
	Decl* d = self.new_decl(is_union ? UNION : STRUCT, first, doc);
	if (!self.type_name(d, is_union ? "union" : "struct")) return false;
	if (!self.interface_impls(d)) return false;
	if (!self.global_attributes(d)) return false;
	bool ok = self.struct_body(d);
	self.finish(d);
	return ok;
}

<*
 struct_body ::= '{' member* '}'
 A broken member is skipped up to its ';' so the other members are kept.
*>
fn bool Parser.struct_body(&self, Decl* parent)
{
	if (!self.expect(LBRACE, "Expected '{'.")) return false;
	while (!self.try_consume(RBRACE))
	{
		if (self.at(EOF) || self.at_unclosed_body_end()) return self.error("Missing '}'.");
		if (!self.member(parent))
		{
			while (!self.at(EOS) && !self.at(RBRACE) && !self.at(EOF) && !self.at_unclosed_body_end())
			{
				if (bracket_depth(self.kind()) > 0)
				{
					if (catch self.skip_group()) return false;
					continue;
				}
				self.advance();
			}
			self.try_consume(EOS);
		}
	}
	return true;
}

fn bool Parser.member(&self, Decl* parent)
{
	sz first = self.i;
	Doc* doc = self.at(DOCS_START) ? self.doc() : null;
	TokenKind k = self.kind();
	if (k == STRUCT || k == UNION || k == BITSTRUCT)
	{
		self.advance();
		Decl* d = self.new_decl(k == STRUCT ? STRUCT : k == UNION ? UNION : BITSTRUCT, first, doc);
		@add(self.a, parent.children, d);
		if (self.at(IDENT))
		{
			self.set_name(d);
			self.advance();
		}
		else if (self.at(TYPE_IDENT) || self.at(CONST_IDENT))
		{
			return self.error("Member names must start with a lower case letter.");
		}
		bool ok;
		if (k == BITSTRUCT)
		{
			ok = self.expect(COLON, "':' followed by bitstruct type (e.g. 'int') was expected here.")
				&& self.type(&d.type, allow_generic: false)
				&& self.global_attributes(d)
				&& self.bitstruct_body(d);
		}
		else
		{
			ok = self.attributes(d) && self.struct_body(d);
		}
		self.finish(d);
		return ok;
	}
	bool is_inline = self.try_consume(INLINE);
	TypeRef type;
	if (!self.type(&type, allow_optional: false)) return false;
	while (true)
	{
		Decl* d = self.new_decl(MEMBER, first, doc);
		d.type = type;
		d.is_inline = is_inline;
		if (!self.at(IDENT)) return self.error("A member name was expected here.");
		self.set_name(d);
		self.advance();
		@add(self.a, parent.children, d);
		if (!self.attributes(d)) return false;
		self.finish(d);
		if (!self.try_consume(COMMA)) break;
		first = self.i;
	}
	return self.expect_eos();
}

fn bool Parser.bitstruct_decl(&self, sz first, Doc* doc)
{
	self.advance();
	Decl* d = self.new_decl(BITSTRUCT, first, doc);
	if (!self.type_name(d, "bitstruct")) return false;
	if (!self.interface_impls(d)) return false;
	if (!self.expect(COLON, "':' followed by bitstruct type (e.g. 'int') was expected here.")) return false;
	if (!self.type(&d.type, allow_generic: false)) return false;
	if (!self.global_attributes(d)) return false;
	bool ok = self.bitstruct_body(d);
	self.finish(d);
	return ok;
}

<*
 bitstruct_body ::= '{' (doc? base_type IDENT (':' expr ('..' expr)?)? attributes ';')* '}'
*>
fn bool Parser.bitstruct_body(&self, Decl* parent)
{
	if (!self.expect(LBRACE, "Expected '{'.")) return false;
	while (!self.try_consume(RBRACE))
	{
		if (self.at(EOF) || self.at_unclosed_body_end()) return self.error("Missing '}'.");
		sz first = self.i;
		Doc* doc = self.at(DOCS_START) ? self.doc() : null;
		Decl* d = self.new_decl(MEMBER, first, doc);
		if (!self.type(&d.type, allow_generic: false, allow_optional: false)) return false;
		if (!self.at(IDENT)) return self.error("Expected a field name for the bitstruct member.");
		self.set_name(d);
		self.advance();
		@add(self.a, parent.children, d);
		if (self.try_consume(COLON))
		{
			Span? bits = self.skip_expr({ EOS, AT_IDENT });
			if (catch bits) return false;
			d.value = bits;
		}
		if (!self.attributes(d)) return false;
		self.finish(d);
		if (!self.expect_eos()) return false;
	}
	return true;
}

fn bool Parser.interface_decl(&self, sz first, Doc* doc)
{
	self.advance();
	Decl* d = self.new_decl(INTERFACE, first, doc);
	if (!self.type_name(d, "interface")) return false;
	if (self.try_consume(COLON))
	{
		do
		{
			TypeRef t;
			if (!self.type(&t, allow_generic: false)) return false;
			@add(self.a, d.interfaces, t);
		}
		while (self.try_consume(COMMA));
	}
	if (!self.global_attributes(d)) return false;
	if (!self.expect(LBRACE, "Expected '{'.")) return false;
	while (!self.try_consume(RBRACE))
	{
		if (self.at(EOF) || self.at_unclosed_body_end()) return self.error("Missing '}'.");
		sz method_first = self.i;
		Doc* method_doc = self.at(DOCS_START) ? self.doc() : null;
		if (!self.at(FN)) return self.error("Interfaces can only have function declarations, and they must start with 'fn'.");
		self.advance();
		Decl* m = self.new_decl(FUNC, method_first, method_doc);
		if (!self.func_header(m)) return false;
		@add(self.a, d.children, m);
		if (!self.expect(LPAREN, "Expected '('.")) return false;
		if (!self.parameters(m, false)) return false;
		if (!self.expect(RPAREN, "Expected ')'.")) return false;
		if (!self.global_attributes(m)) return false;
		if (self.at(LBRACE) || self.at(IMPLIES)) return self.error("An interface method cannot have a body.");
		self.finish(m);
		if (!self.expect(EOS, "Expected ';' after the function declaration.")) return false;
	}
	self.finish(d);
	return true;
}

<*
 enum ::= (ENUM | CONSTSET) TYPE_IDENT interface_impls? (':' INLINE? type? enum_params?)? attributes '{' values '}'
*>
fn bool Parser.enum_decl(&self, sz first, Doc* doc)
{
	bool is_constset = !self.at(ENUM);
	self.advance();
	Decl* d = self.new_decl(is_constset ? CONSTSET : ENUM, first, doc);
	if (!self.type_name(d, is_constset ? "constset" : "enum")) return false;
	if (!self.interface_impls(d)) return false;
	if (self.try_consume(COLON))
	{
		if (!self.at(LPAREN) && !self.at(LBRACE))
		{
			d.is_inline = self.try_consume(INLINE);
			if (d.is_inline && !is_constset) return self.error("'inline' is only allowed on constsets.");
			if (!self.type(&d.type, allow_generic: false)) return false;
		}
		if (self.at(LPAREN))
		{
			if (is_constset) return self.error("Constsets cannot have associated values.");
			self.advance();
			while (!self.try_consume(RPAREN))
			{
				Decl* p = self.new_decl(PARAM, self.i, null);
				if (!self.type(&p.type)) return false;
				if (!self.at(IDENT)) return self.error("Expected a name for the associated value.");
				self.set_name(p);
				self.advance();
				if (!self.attributes(p)) return false;
				self.finish(p);
				@add(self.a, d.params, p);
				if (!self.try_consume(COMMA) && !self.at(RPAREN)) return self.error("Expected ')'.");
			}
		}
	}
	if (!self.global_attributes(d)) return false;
	if (!self.expect(LBRACE, "Expected '{'.")) return false;
	while (!self.try_consume(RBRACE))
	{
		if (self.at(EOF) || self.at_unclosed_body_end()) return self.error("Missing '}'.");
		sz value_first = self.i;
		Doc* value_doc = self.at(DOCS_START) ? self.doc() : null;
		Decl* v = self.new_decl(ENUM_VALUE, value_first, value_doc);
		if (!self.at(CONST_IDENT))
		{
			if (self.at(IDENT) || self.at(TYPE_IDENT)) return self.error("Names of enum constants must be all uppercase.");
			return self.error("A constant name was expected here, did you forget it?");
		}
		self.set_name(v);
		self.advance();
		@add(self.a, d.children, v);
		if (!self.global_attributes(v)) return false;
		if (is_constset && self.try_consume(EQ))
		{
			Span? value = self.skip_expr({ COMMA, RBRACE });
			if (catch value) return false;
			v.value = value;
		}
		else if (!is_constset && self.at(LBRACE))
		{
			Span? value = self.skip_group();
			if (catch value) return false;
			v.value = value;
		}
		self.finish(v);
		if (!self.try_consume(COMMA) && !self.at(RBRACE))
		{
			if (self.at(CONST_IDENT)) return self.error("It looks like a separator is missing here, did you forget a ','?");
			return self.error("Expected '}'.");
		}
	}
	if (!is_constset && !d.children.len()) return self.error("An enum must have at least one value.");
	self.finish(d);
	return true;
}

<*
 faultdef ::= FAULTDEF fault (',' fault)* ';'
 excuse ::= 'excuse' (fault (',' fault)* ';' | '{' fault (',' fault)* ','? '}')
 fault ::= doc? CONST_IDENT attributes
*>
fn bool Parser.faults(&self, sz first, Doc* doc, bool is_excuse)
{
	self.advance();
	bool braced = is_excuse && self.try_consume(LBRACE);
	TokenKind end = braced ? RBRACE : EOS;
	while (!self.try_consume(end))
	{
		sz fault_first = self.i;
		Doc* fault_doc = self.at(DOCS_START) ? self.doc() : null;
		// A single fault takes the doc contract of the whole declaration.
		Decl* f = self.new_decl(FAULT, fault_doc ? fault_first : first, fault_doc ?: doc);
		if (!self.at(CONST_IDENT))
		{
			if (self.at(IDENT) || self.at(TYPE_IDENT)) return self.error("Names of faults must be all uppercase.");
			return self.error("A constant name was expected here, did you forget it?");
		}
		self.set_name(f);
		self.advance();
		self.ast.decls.push(f);
		if (!self.global_attributes(f)) return false;
		self.finish(f);
		if (!self.try_consume(COMMA))
		{
			if (!self.expect(end, braced ? "Expected '}'." : "Expected ';'")) return false;
			break;
		}
	}
	return true;
}

<*
 alias ::= ALIAS TYPE_IDENT attributes '=' (FN optional_type '(' params ')' attributes | expr) ';'
         | ALIAS (IDENT | CONST_IDENT | AT_IDENT) attributes '=' (MODULE module_path | expr) ';'
*>
fn bool Parser.alias_decl(&self, sz first, Doc* doc)
{
	self.advance();
	Decl* d = self.new_decl(ALIAS, first, doc);
	TokenKind name_kind = self.kind();
	switch (name_kind)
	{
		case TYPE_IDENT:
		case IDENT:
		case CONST_IDENT:
		case AT_IDENT:
			self.set_name(d);
			self.advance();
			self.ast.decls.push(d);
		default:
			if (is_type_keyword(name_kind)) return self.error("An alias cannot use the name of a built-in type.");
			return self.error("The alias name was expected here.");
	}
	if (!self.global_attributes(d)) return false;
	if (!self.expect(EQ, "Expected '='.")) return false;
	if (name_kind == TYPE_IDENT && self.try_consume(FN))
	{
		// Function type: the signature is kept as the return type and parameters.
		if (!self.type(&d.type)) return false;
		if (!self.expect(LPAREN, "Expected '('.")) return false;
		if (!self.parameters(d, false)) return false;
		if (!self.expect(RPAREN, "Expected ')'.")) return false;
		if (!self.attributes(d)) return false;
	}
	else if (self.at(MODULE))
	{
		if (name_kind != IDENT) return self.error("A module alias must start with a lower case letter.");
		self.advance();
		d.kind = ALIAS_MODULE;
		Decl path;
		if (!self.at(IDENT)) return self.error("Expected a module path.");
		if (!self.module_path(&path)) return false;
		d.value = path.name_span;
	}
	else
	{
		if (name_kind == TYPE_IDENT && self.is_typelike() && self.peek_type_ends_at(EOS))
		{
			if (!self.type(&d.type)) return false;
			d.value = d.type.span;
		}
		else
		{
			Span? value = self.skip_expr({ EOS });
			if (catch value) return false;
			d.value = value;
		}
	}
	self.finish(d);
	return self.expect_eos();
}

<*
 Whether the type starting here is followed by `end` (so the alias target is a plain type).
*>
fn bool Parser.peek_type_ends_at(&self, TokenKind end)
{
	sz saved = self.i;
	sz errors = self.ast.errors.len();
	TypeRef t;
	bool ok = self.type(&t) && self.at(end);
	self.i = saved;
	while (self.ast.errors.len() > errors) self.ast.errors.pop()!!;
	return ok;
}

<*
 attrdef ::= (ATTRDEF | ATTRMACRO) AT_TYPE_IDENT ('(' params ')')? attributes ('=' attribute (',' attribute)*)? ';'
*>
fn bool Parser.attrdef_decl(&self, sz first, Doc* doc)
{
	self.advance();
	Decl* d = self.new_decl(ATTRDEF, first, doc);
	if (!self.at(AT_TYPE_IDENT)) return self.error("Expected an attribute type name, like '@MyAttr'.");
	self.set_name(d);
	self.advance();
	self.ast.decls.push(d);
	if (self.try_consume(LPAREN))
	{
		if (self.at(RPAREN)) return self.error("At least one parameter was expected after '(' - try removing the '()'.");
		if (!self.parameters(d, false)) return false;
		if (!self.expect(RPAREN, "Expected ')'.")) return false;
	}
	if (!self.global_attributes(d)) return false;
	if (self.try_consume(EQ))
	{
		sz value_first = self.i;
		while (true)
		{
			bool? found = self.attribute(d);
			if (catch found) return false;
			if (!found) return self.error("Expected an attribute name.");
			if (!self.try_consume(COMMA)) break;
		}
		d.value = self.since(value_first);
	}
	self.finish(d);
	return self.expect_eos();
}

// --- Doc contracts

<*
 Parses a doc contract. Contracts are lenient: each `@name` line is kept as text,
 and a line that starts with a string continues the previous one.
*>
fn Doc* Parser.doc(&self)
{
	Doc* doc = alloc::new(self.a, Doc);
	sz first = self.i;
	Span start = self.here();
	doc.text = { start.start + 2, start.len - 2 };
	self.advance();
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
		self.advance();
		sz rest_first = self.i;
		switch (name)
		{
			case "@param":
				if (self.at(LBRACKET)) (void)self.skip_group();
				DocParam p = { .name = self.at(DOCS_EOL) || self.at(DOCS_END) ? "" : self.text() };
				self.skip_doc_line();
				p.span = self.since(line_first);
				@add(self.a, doc.params, p);
			case "@require":
				self.skip_doc_line();
				@add(self.a, doc.requires, self.since(rest_first));
			case "@ensure":
				self.skip_doc_line();
				@add(self.a, doc.ensures, self.since(rest_first));
			case "@return":
				self.skip_doc_line();
				if (self.toks[rest_first].kind != QUESTION) doc.returns = self.since(rest_first);
			case "@pure":
				doc.pure = true;
				self.skip_doc_line();
			case "@deprecated":
				doc.deprecated = true;
				self.skip_doc_line();
			default:
				self.skip_doc_line();
		}
	}
	self.advance();
	doc.span = self.since(first);
	return doc;
}

<*
 Skips to the end of the contract line; a following line that starts with a string continues it.
*>
fn void Parser.skip_doc_line(&self)
{
	while (true)
	{
		while (!self.at(DOCS_EOL) && !self.at(DOCS_END) && !self.at(EOF)) self.advance();
		if (!self.at(DOCS_EOL)) return;
		TokenKind next = self.peek();
		if (next != STRING && next != COLON) return;
		self.advance();
	}
}
