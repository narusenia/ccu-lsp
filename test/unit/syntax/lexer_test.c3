module ccu::syntax::lexer_test;
import ccu::syntax;

<*
 The token kinds of `src`, space separated. Temp allocations: call inside @pool.
*>
fn String kinds(String src)
{
	syntax::Lexed l = syntax::lex(tmem, src);
	DString s;
	s.tinit();
	foreach (i, t : l.tokens)
	{
		if (i) s.append(' ');
		s.append(t.kind.description);
	}
	return s.str_view();
}

fn void identifiers_and_keywords() @test => @pool()
{
	test::eq(kinds("fn void Foo.bar FOO $if $Typeof $x @foo @Bar #e excuse _"),
		"FN VOID TYPE_IDENT DOT IDENT CONST_IDENT CT_IF CT_TYPEOF CT_IDENT AT_IDENT AT_TYPE_IDENT HASH_IDENT IDENT UNDERSCORE EOF");
}

fn void operators() @test => @pool()
{
	test::eq(kinds("+++= ??? ... .. :: [< >] !! ?: => &&& a->b <<= $$x"),
		"CT_CONCAT_ASSIGN CT_TERNARY ELLIPSIS DOTDOT SCOPE LVEC RVEC BANGBANG ELVIS IMPLIES CT_AND IDENT ARROW IDENT SHL_ASSIGN BUILTIN IDENT EOF");
}

fn void numbers() @test => @pool()
{
	test::eq(kinds("1..2 0x1e-1 1.5e-3f 0b101 3u 1.0 0x1p4"),
		"INTEGER DOTDOT INTEGER INTEGER MINUS INTEGER REAL INTEGER INTEGER REAL REAL EOF");
}

fn void strings_and_comments() @test => @pool()
{
	test::eq(kinds(`"a\"b" 'c' ` +++ "`x``y`" +++ ` x"0a" b64"AQ==" /* /* */ */ // c` +++ "\n#e"),
		"STRING CHAR_LITERAL STRING BYTES BYTES HASH_IDENT EOF");
}

fn void doc_contracts() @test => @pool()
{
	String src = "<* Adds.\n More.\n @param x : \"v\"\n @return \"r\"\n*>\nfn";
	test::eq(kinds(src),
		"DOCS_START AT_IDENT IDENT COLON STRING DOCS_EOL AT_IDENT STRING DOCS_EOL DOCS_END FN EOF");
	syntax::Token t = syntax::lex(tmem, src).tokens[0];
	test::eq(src[t.start:t.len].trim(), "<* Adds.\n More.");
	test::eq(kinds("<* Only text *> x // y"), "DOCS_START DOCS_END IDENT EOF");
}

fn void errors_do_not_stop_lexing() @test => @pool()
{
	String src = "\"abc\nx ¥ $ 9";
	syntax::Lexed l = syntax::lex(tmem, src);
	test::eq(kinds(src), "INVALID IDENT INVALID INVALID INTEGER EOF");
	test::eq(l.errors.len(), 3);
	test::eq(src[l.errors[1].start:l.errors[1].len], "¥");
	syntax::Token last = l.tokens[^2];
	test::eq(src[last.start:last.len], "9");
}
