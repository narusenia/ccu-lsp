module ccu::syntax;
import std::collections::list;

struct Token
{
	TokenKind kind;
	uint start;     // byte offset into the source
	uint len;
}

struct SyntaxError
{
	uint start;
	uint len;
	String message;   // static text
}

<*
 The tokens of one source. Ends with an EOF token.
 Errors do not stop lexing: the offending bytes become an INVALID token.
*>
struct Lexed
{
	List{Token} tokens;
	List{SyntaxError} errors;
}

fn void Lexed.free(&self)
{
	self.tokens.free();
	self.errors.free();
}

struct Lexer @private
{
	String src;
	sz pos;
	bool contracts;   // inside <* ... *>: newlines are tokens, comments are not skipped
	Lexed* out;
}

<*
 Splits `src` into tokens, following c3c's lexer (src/compiler/lexer.c).

 @param [&inout] alloc : "Allocator for the token and error lists"
 @require src.len < uint::max : "Offsets are 32-bit"
*>
fn Lexed lex(Allocator alloc, String src)
{
	Lexed out;
	out.tokens.init(alloc, src.len / 4 + 16);
	out.errors.init(alloc);
	Lexer l = { .src = src, .out = &out };
	if (src.starts_with("#!")) l.skip_line();
	while (l.next_token()) {}
	return out;
}

fn char Lexer.peek(&self, sz ahead = 0) @inline
{
	sz i = self.pos + ahead;
	return i < self.src.len ? self.src[i] : 0;
}

fn bool Lexer.match(&self, char c) @inline
{
	if (self.peek() != c) return false;
	self.pos++;
	return true;
}

fn void Lexer.skip_line(&self)
{
	while (self.pos < self.src.len && self.src[self.pos] != '\n') self.pos++;
}

fn bool Lexer.emit(&self, TokenKind kind, sz start)
{
	self.out.tokens.push({ kind, (uint)start, (uint)(self.pos - start) });
	return kind != EOF;
}

fn bool Lexer.error(&self, sz start, String message)
{
	if (self.pos == start) self.pos++;
	if (self.pos > self.src.len) self.pos = self.src.len;
	self.out.errors.push({ (uint)start, (uint)(self.pos - start), message });
	return self.emit(INVALID, start);
}

fn bool is_lower(char c) @inline => c >= 'a' && c <= 'z';
fn bool is_upper(char c) @inline => c >= 'A' && c <= 'Z';
fn bool is_digit(char c) @inline => c >= '0' && c <= '9';
fn bool is_letter_(char c) @inline => is_lower(c) || is_upper(c) || c == '_';
fn bool is_alnum_(char c) @inline => is_letter_(c) || is_digit(c);

fn void Lexer.skip_whitespace(&self)
{
	while (self.pos < self.src.len)
	{
		switch (self.src[self.pos])
		{
			case '\n':
				if (self.contracts) return;
				self.pos++;
			case ' ':
			case '\t':
			case '\r':
				self.pos++;
			case '/':
				if (self.contracts) return;
				switch (self.peek(1))
				{
					case '/':
						self.skip_line();
					case '*':
						self.pos += 2;
						self.skip_block_comment();
					default:
						return;
				}
			default:
				return;
		}
	}
}

<*
 Skips a block comment after its opening, allowing nesting. EOF ends it silently, as in c3c.
*>
fn void Lexer.skip_block_comment(&self)
{
	int depth = 1;
	while (self.pos < self.src.len)
	{
		char c = self.src[self.pos];
		if (c == '*' && self.peek(1) == '/')
		{
			self.pos += 2;
			if (--depth == 0) return;
			continue;
		}
		if (c == '/' && self.peek(1) == '*')
		{
			self.pos += 2;
			depth++;
			continue;
		}
		self.pos++;
	}
}

<*
 @return "False after the EOF token"
*>
fn bool Lexer.next_token(&self)
{
	self.skip_whitespace();
	sz start = self.pos;
	if (start >= self.src.len) return self.emit(EOF, start);
	char c = self.src[self.pos++];
	switch (c)
	{
		case '\n':
			return self.emit(DOCS_EOL, start);
		case '@':
			if (is_letter_(self.peek())) return self.ident(start, AT_IDENT, AT_CONST_IDENT, AT_TYPE_IDENT);
			return self.emit(AT, start);
		case '\'':
			return self.quoted(start, '\'', CHAR_LITERAL);
		case '"':
			return self.quoted(start, '"', STRING);
		case '`':
			return self.raw_string(start);
		case '#':
			sz i = self.pos;
			while (i < self.src.len && self.src[i] == '_') i++;
			if (i < self.src.len && is_lower(self.src[i])) return self.ident(start, HASH_IDENT, INVALID, INVALID);
			return self.emit(HASH, start);
		case '$':
			if (self.match('$'))
			{
				if (is_letter_(self.peek())) return self.emit(BUILTIN, start);
				return self.error(start, "Expected a letter after $$.");
			}
			return self.ident(start, CT_IDENT, CT_CONST_IDENT, CT_TYPE_IDENT);
		case ',': return self.emit(COMMA, start);
		case ';': return self.emit(EOS, start);
		case '{': return self.emit(LBRACE, start);
		case '}': return self.emit(RBRACE, start);
		case '(': return self.emit(LPAREN, start);
		case ')': return self.emit(RPAREN, start);
		case ']': return self.emit(RBRACKET, start);
		case '~': return self.emit(BIT_NOT, start);
		case '[': return self.emit(self.match('<') ? LVEC : LBRACKET, start);
		case '.':
			if (!self.match('.')) return self.emit(DOT, start);
			return self.emit(self.match('.') ? ELLIPSIS : DOTDOT, start);
		case ':': return self.emit(self.match(':') ? SCOPE : COLON, start);
		case '!':
			if (self.match('!')) return self.emit(BANGBANG, start);
			return self.emit(self.match('=') ? NOT_EQUAL : BANG, start);
		case '/': return self.emit(self.match('=') ? DIV_ASSIGN : DIV, start);
		case '*':
			if (self.contracts && self.match('>'))
			{
				self.contracts = false;
				return self.emit(DOCS_END, start);
			}
			return self.emit(self.match('=') ? MULT_ASSIGN : STAR, start);
		case '=':
			if (self.match('>')) return self.emit(IMPLIES, start);
			return self.emit(self.match('=') ? EQEQ : EQ, start);
		case '^': return self.emit(self.match('=') ? BIT_XOR_ASSIGN : BIT_XOR, start);
		case '?':
			if (self.match('?')) return self.emit(self.match('?') ? CT_TERNARY : QUESTQUEST, start);
			return self.emit(self.match(':') ? ELVIS : QUESTION, start);
		case '<':
			if (self.match('<')) return self.emit(self.match('=') ? SHL_ASSIGN : SHL, start);
			if (!self.contracts && self.match('*')) return self.doc_start(start);
			return self.emit(self.match('=') ? LESS_EQ : LESS, start);
		case '>':
			if (self.match('>')) return self.emit(self.match('=') ? SHR_ASSIGN : SHR, start);
			if (self.match(']')) return self.emit(RVEC, start);
			return self.emit(self.match('=') ? GREATER_EQ : GREATER, start);
		case '%': return self.emit(self.match('=') ? MOD_ASSIGN : MOD, start);
		case '&':
			if (self.match('&')) return self.emit(self.match('&') ? CT_AND : AND, start);
			return self.emit(self.match('=') ? BIT_AND_ASSIGN : AMP, start);
		case '|':
			if (self.match('|')) return self.emit(self.match('|') ? CT_OR : OR, start);
			return self.emit(self.match('=') ? BIT_OR_ASSIGN : BIT_OR, start);
		case '+':
			if (self.match('+'))
			{
				if (!self.match('+')) return self.emit(PLUSPLUS, start);
				return self.emit(self.match('=') ? CT_CONCAT_ASSIGN : CT_CONCAT, start);
			}
			return self.emit(self.match('=') ? PLUS_ASSIGN : PLUS, start);
		case '-':
			if (self.match('>')) return self.emit(ARROW, start);
			if (self.match('-')) return self.emit(MINUSMINUS, start);
			return self.emit(self.match('=') ? MINUS_ASSIGN : MINUS, start);
		case 'x':
			char q = self.peek();
			if (q == '"' || q == '\'' || q == '`') return self.byte_array(start, 1);
			return self.ident(start, IDENT, CONST_IDENT, TYPE_IDENT);
		case 'b':
			char q = self.peek(2);
			if (self.peek() == '6' && self.peek(1) == '4' && (q == '"' || q == '\'' || q == '`'))
			{
				return self.byte_array(start, 3);
			}
			return self.ident(start, IDENT, CONST_IDENT, TYPE_IDENT);
		default:
			if (is_digit(c)) return self.number(start);
			if (is_letter_(c)) return self.ident(start, IDENT, CONST_IDENT, TYPE_IDENT);
			if (c >= 0x80)
			{
				while (self.pos < self.src.len && self.src[self.pos] >= 0x80 && self.src[self.pos] < 0xC0) self.pos++;
				return self.error(start, "This character may not be placed outside of a string or comment.");
			}
			return self.error(start, "This character may not be placed outside of a string or comment.");
	}
}

<*
 Scans an identifier whose first character (or prefix @ # $) starts at `start`.
 Case decides the kind, as in c3c: foo IDENT, FOO CONST_IDENT, Foo TYPE_IDENT.
*>
fn bool Lexer.ident(&self, sz start, TokenKind normal, TokenKind const_kind, TokenKind type_kind)
{
	bool prefixed = normal != IDENT;
	self.pos = prefixed ? start + 1 : start;
	while (self.peek() == '_') self.pos++;
	TokenKind kind = INVALID;
	bool bad_digit;
	while (true)
	{
		char c = self.peek();
		if (is_lower(c))
		{
			if (kind == INVALID) kind = normal;
			if (kind == const_kind) kind = type_kind;
		}
		else if (is_upper(c))
		{
			if (kind == INVALID) kind = const_kind;
		}
		else if (is_digit(c))
		{
			if (kind == INVALID) bad_digit = true;
		}
		else if (c != '_')
		{
			break;
		}
		self.pos++;
	}
	if (bad_digit) return self.error(start, "A letter must precede any digit.");
	if (kind == INVALID)
	{
		sz len = self.pos - start;
		if (!prefixed && len == 1) return self.emit(UNDERSCORE, start);
		if (prefixed && len == 1) return self.error(start, "An identifier was expected after the prefix.");
		return self.error(start, "An identifier may not consist of only '_' characters.");
	}
	if (kind == IDENT || kind == CT_IDENT || kind == CT_TYPE_IDENT)
	{
		TokenKind? kw = keyword(self.src[start:self.pos - start]);
		if (try kw)
		{
			// `return` is an ordinary word in doc contracts (@return).
			kind = self.contracts && kw == RETURN ? IDENT : kw;
		}
	}
	return self.emit(kind, start);
}

<*
 shortcut: linear scan over the ~100 keywords; switch to a perfect hash if lexing the stdlib gets slow.
*>
fn TokenKind? keyword(String word)
{
	for (TokenKind k = VOID; k <= CT_VAARG; k++)
	{
		if (k.text == word) return k;
	}
	return NOT_FOUND~;
}

<*
 Integers and reals, loosely: c3c reports malformed literals; here a literal only has to end.
*>
fn bool Lexer.number(&self, sz start)
{
	bool hex = self.src[start] == '0' && (self.peek() | 32) == 'x';
	bool real;
	while (true)
	{
		char c = self.peek();
		char lower = c | 32;
		if ((lower == 'e' && !hex) || (lower == 'p' && hex))
		{
			real = true;
			self.pos++;
			if (self.peek() == '+' || self.peek() == '-') self.pos++;
			continue;
		}
		if (is_alnum_(c))
		{
			if (!hex && (lower == 'f' || lower == 'd')) real = true;
			self.pos++;
			continue;
		}
		// `1..2` is a range, not a real.
		if (c == '.' && self.peek(1) != '.' && !real)
		{
			real = true;
			self.pos++;
			continue;
		}
		break;
	}
	return self.emit(real ? REAL : INTEGER, start);
}

<*
 A "string" or 'char' literal; it may not span lines.
*>
fn bool Lexer.quoted(&self, sz start, char quote, TokenKind kind)
{
	while (self.pos < self.src.len)
	{
		char c = self.src[self.pos];
		if (c == '\n') break;
		self.pos++;
		if (c == quote) return self.emit(kind, start);
		if (c == '\\' && self.peek() != '\n') self.pos++;
	}
	if (self.pos > self.src.len) self.pos = self.src.len;
	return self.error(start, quote == '"'
		? "The end of the line was reached while parsing the string."
		: "The end of the line was reached while parsing the character literal.");
}

<*
 A `raw string`; it may span lines, and `` is an escaped backtick.
*>
fn bool Lexer.raw_string(&self, sz start)
{
	while (self.pos < self.src.len)
	{
		char c = self.src[self.pos++];
		if (c != '`') continue;
		if (self.peek() != '`') return self.emit(STRING, start);
		self.pos++;
	}
	return self.error(start, "Reached the end of the file looking for the end of the raw string.");
}

<*
 x"0a0b" or b64"AQID"; `prefix` is the length of x or b64.
*>
fn bool Lexer.byte_array(&self, sz start, sz prefix)
{
	self.pos = start + prefix;
	char quote = self.src[self.pos++];
	while (self.pos < self.src.len)
	{
		if (self.src[self.pos++] == quote) return self.emit(BYTES, start);
	}
	return self.error(start, "The byte literal is missing its closing quote.");
}

<*
 After the doc opener: like c3c, the token runs up to the first contract line
 (`@name` at the start of a line) or the closer, so it includes the description
 and trailing whitespace. Contract mode follows.
*>
fn bool Lexer.doc_start(&self, sz start)
{
	bool line_start = true;
	for (; self.pos < self.src.len; self.pos++)
	{
		char c = self.src[self.pos];
		if (c == '*' && self.peek(1) == '>') break;
		if (c == '@' && line_start && is_lower(self.peek(1))) break;
		if (c == '\n')
		{
			line_start = true;
		}
		else if (c != ' ' && c != '\t' && c != '\r')
		{
			line_start = false;
		}
	}
	self.contracts = true;
	return self.emit(DOCS_START, start);
}
