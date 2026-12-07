module ccu::syntax::parser_test;
import std::io, std::collections::list, ccu::syntax;

<*
 "KIND name" per top-level declaration, then "! message @offset" per error.
 Temp allocations: call inside @pool.
*>
fn String outline(String src)
{
	syntax::Ast* ast = syntax::parse(src);
	defer ast.free();
	DString s;
	s.tinit();
	foreach (d : ast.decls)
	{
		if (s.len()) s.append(' ');
		s.appendf("%s %s", d.kind, d.name);
	}
	foreach (e : ast.errors) s.appendf(" ! %s @%d", e.message, e.start);
	return s.str_view();
}

<*
 Parses `src`, which must have no errors, and returns its first declaration.
 The caller frees the Ast.
*>
fn syntax::Decl* first_decl(String src, syntax::Ast** out)
{
	syntax::Ast* ast = syntax::parse(src);
	*out = ast;
	test::eq(ast.errors.len(), 0);
	return ast.decls[0];
}

fn void top_level_declarations() @test => @pool()
{
	String src = `
module foo::bar <Type> @private;
import std::io, std::collections::list @public;
const int X = 1 + (2 * 3);
const Y = 4;
int a, b;
tlocal Type? c @local = {};
extern fn void puts(ZString s);
extern int errno;
alias Callback = fn void(int x);
alias List2 = List{int};
alias io2 = module std::io;
alias @m = foo::@bar;
typedef Id (Printable) = inline int @align(8);
attrdef @Opt(x) = @inline, @private;
excuse A, B;
excuse { C, D, }
faultdef E;
$assert X > 0 : "positive";
`;
	test::eq(outline(src),
		"MODULE foo::bar IMPORT std::io IMPORT std::collections::list CONST X CONST Y VAR a VAR b VAR c "
		"FUNC puts VAR errno ALIAS Callback ALIAS List2 ALIAS_MODULE io2 ALIAS @m TYPEDEF Id ATTRDEF @Opt "
		"FAULT A FAULT B FAULT C FAULT D FAULT E CT_DIRECTIVE ");
}

fn void functions_and_macros() @test => @pool()
{
	syntax::Ast* ast;
	syntax::Decl* f = first_decl("fn int? List{int}.get(&self, sz i = 0, args...) <Type> @inline { return self[i]; }", &ast);
	defer ast.free();
	test::eq(f.kind, syntax::DeclKind.FUNC);
	test::eq(f.name, "get");
	test::eq(ast.text(f.type.span), "int?");
	test::eq(f.type.optional, true);
	test::eq(ast.text(f.parent.span), "List{int}");
	test::eq(f.parent.name, "List");
	test::eq(f.params.len(), 3);
	test::eq(f.params[0].name, "self");
	test::eq(ast.text(f.params[1].init.span), "0");
	test::eq(f.params[2].is_vararg, true);
	test::eq(f.attrs[0].name, "@inline");
	test::eq(f.generics[0], "Type");
	test::eq(ast.text(f.body.span), "{ return self[i]; }");

	test::eq(outline("macro @each(list; @body(it)) { $for var $i = 0; $i < 3; $i++: @body($i); $endfor }"
		" macro Foo.m(self) => 1; macro int sq(x) => x * x; fn void f() => @pool() { }"),
		"MACRO @each MACRO m MACRO sq FUNC f");
	syntax::Ast* m;
	syntax::Decl* d = first_decl("macro @each(#list; @body(it)) {}", &m);
	defer m.free();
	test::eq(d.params.len(), 2);
	test::eq(d.params[1].kind, syntax::DeclKind.BODY_PARAM);
	test::eq(d.params[1].params[0].name, "it");
}

fn void types_and_members() @test => @pool()
{
	syntax::Ast* ast;
	syntax::Decl* s = first_decl(`
struct Foo (Printable) @packed
{
	inline Bar base;
	int[<4>] @simd v;
	std::io::File*[2] files;
	int x, y @align(4);
	union { int i; float f; }
	struct inner { char c; }
	bitstruct flags : char { bool a : 0; bool b : 1..2; }
}`, &ast);
	defer ast.free();
	test::eq(s.kind, syntax::DeclKind.STRUCT);
	test::eq(s.interfaces[0].name, "Printable");
	test::eq(s.children.len(), 8);
	test::eq(s.children[0].is_inline, true);
	test::eq(s.children[2].type.path, "std::io");
	test::eq(s.children[2].type.name, "File");
	test::eq(ast.text(s.children[2].type.span), "std::io::File*[2]");
	test::eq(s.children[4].name, "y");
	test::eq(s.children[5].kind, syntax::DeclKind.UNION);
	test::eq(s.children[5].name, "");
	test::eq(s.children[5].children.len(), 2);
	test::eq(s.children[6].name, "inner");
	test::eq(s.children[7].children[1].name, "b");
	test::eq(ast.text(s.children[7].children[1].value), "1..2");
}

fn void enums_and_interfaces() @test => @pool()
{
	syntax::Ast* ast;
	syntax::Decl* e = first_decl("enum Color : char (String name, int rgb) @local { RED { \"red\", 0xff0000 }, GREEN { \"g\", 0 }, }", &ast);
	defer ast.free();
	test::eq(ast.text(e.type.span), "char");
	test::eq(e.params.len(), 2);
	test::eq(e.children.len(), 2);
	test::eq(e.children[1].name, "GREEN");
	test::eq(e.visibility, syntax::Visibility.LOCAL);

	test::eq(outline("constset Flags : inline int { A = 1 << 0, B = 2 } interface Shape : Base { fn double area(); fn void f(int x) @optional; }"),
		"CONSTSET Flags INTERFACE Shape");
}

fn void doc_contracts() @test => @pool()
{
	syntax::Ast* ast;
	syntax::Decl* f = first_decl(`<*
 Adds two numbers.

 @param [in] a : "The first"
   "continued"
 @param b
 @require a > 0, b > 0 : "positive"
 @ensure return > a
 @return "The sum"
 @return? NOT_FOUND
 @pure
*>
fn int add(int a, int b) => a + b;`, &ast);
	defer ast.free();
	syntax::Doc* doc = f.doc;
	test::eq(ast.text(doc.text).trim(), "Adds two numbers.");
	test::eq(doc.params.len(), 2);
	test::eq(doc.params[0].name, "a");
	test::eq(doc.params[1].name, "b");
	test::eq(ast.text(doc.requires[0].span), `a > 0, b > 0 : "positive"`);
	test::eq(ast.text(doc.ensures[0].span), "return > a");
	test::eq(ast.text(doc.returns), `"The sum"`);
	test::eq(doc.pure, true);
	test::eq(f.span.start, 0u);
}

fn String dump_exprs(syntax::Ast* ast, List{syntax::Expr*} list)
{
	DString s;
	s.tinit();
	foreach (i, e : list)
	{
		if (i) s.append(' ');
		dump_expr(&s, ast, e);
	}
	return s.str_view();
}

fn void doc_contract_expressions() @test => @pool()
{
	syntax::Ast* ast;
	syntax::Decl* f = first_decl(`<*
 @param [&inout] list : "The list"
 @param [out] $Type
 @param #expr
   : "An expression"
 @param ...
 @require list.len > 0, $defined(#expr) : "first"
   "second"
 @require [list] list != null
 @ensure return > 0, return < list.len
 @return? NOT_FOUND, io::EOF : "maybe"
*>
macro int f(list, $Type, #expr, ...) => 0;`, &ast);
	defer ast.free();
	syntax::Doc* doc = f.doc;
	test::eq(doc.params.len(), 4);
	test::eq(doc.params[0].name, "list");
	test::eq(doc.params[0].modifier, syntax::ParamModifier.INOUT);
	test::eq(doc.params[0].by_ref, true);
	test::eq(ast.text(doc.params[0].description), `"The list"`);
	test::eq(doc.params[1].name, "$Type");
	test::eq(doc.params[1].modifier, syntax::ParamModifier.OUT);
	test::eq(doc.params[1].by_ref, false);
	test::eq(doc.params[2].name, "#expr");
	test::eq(ast.text(doc.params[2].name_span), "#expr");
	test::eq(ast.text(doc.params[2].description), `"An expression"`);
	test::eq(doc.params[3].name, "");
	test::eq(doc.params[3].modifier, syntax::ParamModifier.NONE);

	test::eq(doc.requires.len(), 2);
	test::eq(dump_exprs(ast, doc.requires[0].exprs), "(> (ACCESS list len) 0) ($defined #expr)");
	test::eq(ast.text(doc.requires[0].message), "\"first\"\n   \"second\"");
	test::eq(doc.requires[1].param, "list");
	test::eq(dump_exprs(ast, doc.requires[1].exprs), "(!= list null)");
	test::eq(doc.requires[1].message.len, 0u);
	test::eq(dump_exprs(ast, doc.ensures[0].exprs), "(> return 0) (< return (ACCESS list len))");
	test::eq(doc.ensures[0].exprs[0].left.kind, syntax::ExprKind.IDENT);
	test::eq(dump_exprs(ast, doc.faults), "NOT_FOUND io::EOF");
	test::eq(doc.returns.len, 0u);
}

fn void doc_contract_errors() @test => @pool()
{
	// Each broken line is reported once; the other lines and the function are kept.
	String src = `<*
 @param [foo] a
 @param X
 @param b "no colon"
 @require a > : "x"
 @require a "no colon"
 @ensure int x
 @return? A "x"
 @return "one"
 @return "two"
 @pure
 @pure
 @custom bar
 @require a > 0
*>
fn void ok(int a, int b) {}`;
	test::eq(outline(src), "FUNC ok"
		" ! 'in', 'out', 'inout', 'init', 'drop' or 'own' was expected. @12"
		" ! This is not a valid parameter name. @27"
		" ! Expected a ':' before the description. @37"
		" ! An expression was expected. @64"
		" ! Expected a ':' before the description. @80"
		" ! This looks like a declaration, which isn't allowed here. @107"
		" ! You need to use ':' before the description. @120"
		" ! Only one `@return` directive is allowed per contract. @148"
		" ! Multiple '@pure' declarations, please remove one. @162"
		" ! Expected a string description for the custom contract '@custom'. @177");
	syntax::Ast* ast = syntax::parse(src);
	defer ast.free();
	syntax::Doc* doc = ast.decls[0].doc;
	test::eq(doc.params.len(), 3);
	test::eq(doc.requires.len(), 3);
	test::eq(dump_exprs(ast, doc.requires[2].exprs), "(> a 0)");
	test::eq(ast.text(doc.returns), `"one"`);
	// A lambda body runs past the contract end; the parser comes back to the line end.
	test::eq(outline("<*\n @require fn void() {\n*>\nfn void g() {}"), "FUNC g ! Unexpected '<EOL>' found when expecting a statement. @24");
}

fn void recovers_at_the_next_declaration() @test => @pool()
{
	// A broken signature, a broken global and an unclosed body.
	test::eq(outline("fn void a(,) {}\nint 5;\nfn void b() {\n  x = 1;\nstruct Foo { int x; }\nfn void c() {}"),
		"FUNC a FUNC b STRUCT Foo FUNC c ! Expected a parameter. @10 ! The name of a global variable was expected here @20 ! This bracket is never closed. @35");
}

fn void keeps_blocks_cut_off_by_an_unclosed_brace() @test => @pool()
{
	// The statements before the cut stay, at every level; one error, for the innermost bracket.
	test::eq(body("fn void f() {\n  int a;\n  if (a) {\n    int b;\n    do {\n      b = 1;\nfn void g() {}"),
		"{(DECLARE int a) (IF a {(DECLARE int b)})} ! This bracket is never closed. @52");   // `do` needs its `while`
	test::eq(body("fn void f() {\n  int a;\n  x = fn () { int c;\n"), "{(DECLARE int a)} ! This bracket is never closed. @35");
}

fn void recovers_inside_struct_bodies() @test => @pool()
{
	syntax::Ast* ast = syntax::parse("struct Foo { int a; 3 b; int c; }\nfn void f() {}");
	defer ast.free();
	test::eq(ast.errors.len(), 1);
	test::eq(ast.decls.len(), 2);
	test::eq(ast.decls[0].children.len(), 2);
	test::eq(ast.decls[0].children[1].name, "c");
}

fn void lexer_errors_are_not_repeated() @test => @pool()
{
	test::eq(outline("int x = ¥;"), "VAR x ! This character may not be placed outside of a string or comment. @8 ! An expression was expected. @10");
}

// --- Statements and expressions

<*
 Prints `e` as an s-expression: leaves as their source text, operators by their
 spelling (`post++` for postfix ones), other nodes by their kind.
*>
fn void dump_expr(DString* s, syntax::Ast* ast, syntax::Expr* e)
{
	if (!e)
	{
		s.append('_');
		return;
	}
	switch (e.kind)
	{
		case IDENT:
		case CT_IDENT:
		case HASH_IDENT:
		case BUILTIN:
		case LITERAL:
		case TYPE:
		case VAARG:
			s.append(ast.text(e.span));
			return;
		case UNARY:
		case BINARY:
		case TERNARY:
		case RANGE:
		case CT_CALL:
			s.appendf("(%s", e.op.text);
		case POST_UNARY:
			s.appendf("(post%s", e.op.text);
		default:
			s.appendf("(%s", e.kind);
	}
	if (e.name.len) s.appendf(" %s", e.name);
	if (e.type) s.appendf(" %s", ast.text(e.type.span));
	foreach (child : (syntax::Expr*[3]){ e.left, e.right, e.third })
	{
		if (child || (e.kind == TERNARY && !e.right && !child))
		{
			s.append(' ');
			dump_expr(s, ast, child);
		}
	}
	foreach (child : e.list)
	{
		s.append(' ');
		dump_expr(s, ast, child);
	}
	if (e.decl && e.kind != LAMBDA)
	{
		s.append(' ');
		dump_decl(s, ast, e.decl);
	}
	syntax::Stmt* child_body = e.kind == LAMBDA ? e.decl.body : e.body;
	if (child_body)
	{
		s.append(' ');
		dump_stmt(s, ast, child_body);
	}
	s.append(')');
}

fn void dump_decl(DString* s, syntax::Ast* ast, syntax::Decl* d)
{
	if (d.kind == BODY_PARAM)
	{
		s.append(';');
		foreach (i, p : d.params) s.appendf("%s%s", i ? "," : "", p.name);
		return;
	}
	if (d.type.span.len) s.appendf("%s ", ast.text(d.type.span));
	if (d.is_ref) s.append('&');
	s.append(d.name);
	if (d.init)
	{
		s.append('=');
		dump_expr(s, ast, d.init);
	}
}

<*
 Prints `st` as an s-expression: `{...}` for blocks, the expression of an
 expression statement, `(KIND label op init expr incr decls args body else stmts)` otherwise.
*>
fn void dump_stmt(DString* s, syntax::Ast* ast, syntax::Stmt* st)
{
	switch (st.kind)
	{
		case COMPOUND:
			s.append('{');
			foreach (i, child : st.stmts)
			{
				if (i) s.append(' ');
				dump_stmt(s, ast, child);
			}
			s.append('}');
			return;
		case EXPR:
			dump_expr(s, ast, st.expr);
			return;
		default:
			break;
	}
	s.appendf("(%s", st.kind);
	if (st.label.len) s.appendf(" %s", ast.text(st.label));
	if (st.op != INVALID) s.appendf(" %s", st.op.text);
	foreach (e : (syntax::Expr*[3]){ st.init, st.expr, st.incr })
	{
		if (!e) continue;
		s.append(' ');
		dump_expr(s, ast, e);
	}
	foreach (d : st.decls)
	{
		s.append(' ');
		dump_decl(s, ast, d);
	}
	foreach (e : st.args)
	{
		s.append(' ');
		dump_expr(s, ast, e);
	}
	foreach (child : (syntax::Stmt*[2]){ st.body, st.else_body })
	{
		if (!child) continue;
		s.append(' ');
		dump_stmt(s, ast, child);
	}
	foreach (child : st.stmts)
	{
		s.append(' ');
		dump_stmt(s, ast, child);
	}
	s.append(')');
}

<*
 The initializer of `int x = <expr>;`, dumped, then " ! message" per error. Temp allocated.
*>
fn String expr(String src)
{
	syntax::Ast* ast = syntax::parse(string::tformat("int x = %s;", src));
	defer ast.free();
	DString s;
	s.tinit();
	if (ast.decls.len() && ast.decls[0].init) dump_expr(&s, ast, ast.decls[0].init);
	foreach (e : ast.errors) s.appendf(" ! %s", e.message);
	return s.str_view();
}

<*
 The body of the first function or macro in `src`, dumped, then " ! message @offset" per error. Temp allocated.
*>
fn String body(String src)
{
	syntax::Ast* ast = syntax::parse(src);
	defer ast.free();
	DString s;
	s.tinit();
	if (ast.decls.len() && ast.decls[0].body) dump_stmt(&s, ast, ast.decls[0].body);
	foreach (e : ast.errors) s.appendf(" ! %s @%d", e.message, e.start);
	return s.str_view();
}

fn void expression_precedence() @test => @pool()
{
	test::eq(expr("a + b * c - d"), "(- (+ a (* b c)) d)");
	test::eq(expr("a = b += 1"), "(= a (+= b 1))");
	test::eq(expr("a || b && c == d < e"), "(|| a (&& b (< (== c d) e)))");
	test::eq(expr("a || b && c == d"), "(|| a (&& b (== c d)))");
	test::eq(expr("x & 1 << 2 | y"), "(| (& x (<< 1 2)) y)");
	test::eq(expr("a ?? b ?? c"), "(?? a (?? b c))");
	test::eq(expr("a + b ?? c"), "(+ a (?? b c))");
	test::eq(expr("c ? a : b ? d : e"), "(? c a (? b d e))");
	test::eq(expr("a ?: b"), "(?: a _ b)");
	test::eq(expr("$a ??? 1 : 2"), "(??? $a 1 2)");
	test::eq(expr("$a &&& $b ||| $c"), "(||| (&&& $a $b) $c)");
	test::eq(expr("\"a\" \"b\" +++ \"c\""), "(+++ \"a\" \"b\" \"c\")");
	test::eq(expr("-x.y++"), "(- (post++ (ACCESS x y)))");
	test::eq(expr("&&a + *p"), "(+ (&& a) (* p))");
	test::eq(expr("!!foo()!"), "(!! (post! (CALL foo)))");
	test::eq(expr("foo()!! + FAIL~"), "(+ (post!! (CALL foo)) (post~ FAIL))");
	test::eq(expr("~x"), "(~ x)");
}

fn void expression_shapes() @test => @pool()
{
	test::eq(expr("(int)x + 1"), "(+ (CAST int x) 1)");
	test::eq(expr("(a + b) * c"), "(* (GROUP (+ a b)) c)");
	test::eq(expr("(Foo){ .x = 1, .y.z = 2 }"), "(INITIALIZER Foo (DESIGNATOR 1 (ACCESS x)) (DESIGNATOR 2 (ACCESS y) (ACCESS z)))");
	test::eq(expr("{ [0] = 2, [1..2] = 3 }"), "(INITIALIZER (DESIGNATOR 2 (SUBSCRIPT 0)) (DESIGNATOR 3 (SUBSCRIPT (.. 1 2))))");
	test::eq(expr("{ 1, { 2 }, ...rest, }"), "(INITIALIZER 1 (INITIALIZER 2) (SPLAT rest))");
	test::eq(expr("(List{int}){ 1 }"), "(INITIALIZER List{int} 1)");
	test::eq(expr("Foo::size + int[4]::len"), "(+ (TYPE_PROPERTY size Foo) (TYPE_PROPERTY len int[4]))");
	test::eq(expr("List{int}::typeid"), "(TYPE_PROPERTY typeid List{int})");
	test::eq(expr("std::io::printn(\"x\")"), "(CALL std::io::printn \"x\")");
	test::eq(expr("List{int}.new(mem).len"), "(ACCESS (CALL (ACCESS List{int} new) mem) len)");
	test::eq(expr("a[^1] + a.[0]"), "(+ (SUBSCRIPT a (^ 1)) (SUBSCRIPT a 0))");
	test::eq(expr("a[1..^2]"), "(SUBSCRIPT a (.. 1 (^ 2)))");
	test::eq(expr("a[..2]"), "(SUBSCRIPT a (.. 2))");
	test::eq(expr("a[2:3]"), "(SUBSCRIPT a (: 2 3))");
	test::eq(expr("a[2..]"), "(SUBSCRIPT a (.. 2))");
	test::eq(expr("a[2:]"), " ! Length-ranges using ':' may not elide the length.");
	test::eq(expr("foo{int, 4}(1)"), "(CALL (GENERIC foo int 4) 1)");
	test::eq(expr("foo(x: 1, $eval(\"y\"): 2, ...$vaarg)"), "(CALL foo (NAMED_ARG x 1) (NAMED_ARG ($eval \"y\") 2) (SPLAT $vaarg))");
	test::eq(expr("foo() @inline @pure"), "(CALL foo)");
	test::eq(expr("foo() @bar"), " ! Only '@pure', '@inline' and '@noinline' are valid attributes for calls.");
	test::eq(expr("$defined(x.y, int z = 1) &&& $eval(\"a\")"), "(&&& ($defined (ACCESS x y) (DECL int z=1)) ($eval \"a\"))");
	test::eq(expr("$stringify(#e) +++ $$FILE"), "(+++ ($stringify #e) $$FILE)");
	test::eq(expr("$vaarg[0] + $vaarg.len + lengthof(a)"), "(+ (+ (SUBSCRIPT $vaarg 0) (ACCESS $vaarg len)) (lengthof a))");
	test::eq(expr("$$trap()"), "(CALL $$trap)");
	test::eq(expr("$feat(FOO) &&& $reflect(x) &&& $embed(\"f\", 2)"), "(&&& (&&& ($feat FOO) ($reflect x)) ($embed \"f\" 2))");
	test::eq(expr("$Typeof(x)::size"), "(TYPE_PROPERTY size $Typeof(x))");
	test::eq(expr("1 +"), " ! An expression was expected.");

	syntax::Ast* ast = syntax::parse("int x = io::@foo;");
	defer ast.free();
	syntax::Expr* e = ast.decls[0].init;
	test::eq(e.path, "io");
	test::eq(e.name, "@foo");
	test::eq(ast.text(e.span), "io::@foo");
}

fn void lambdas_and_trailing_bodies() @test => @pool()
{
	test::eq(expr("fn int(int a, b) => a * b"), "(LAMBDA {(RETURN (* a b))})");
	test::eq(expr("fn void() { return; }"), "(LAMBDA {(RETURN)})");
	test::eq(expr("@pool() { x = 1; }"), "(CALL @pool {(= x 1)})");
	test::eq(expr("@each(list; int i, v) { }"), "(CALL @each list ;i,v {})");
	test::eq(expr("@each(list; int i)"), " ! Expected a macro body here.");

	syntax::Ast* ast = syntax::parse("int x = fn int?(int a = 1) @inline => a;");
	defer ast.free();
	syntax::Decl* f = ast.decls[0].init.decl;
	test::eq(f.kind, syntax::DeclKind.FUNC);
	test::eq(ast.text(f.type.span), "int?");
	test::eq(f.params[0].name, "a");
	test::eq(ast.text(f.params[0].init.span), "1");
	test::eq(f.attrs[0].name, "@inline");

	// Short bodies: `=> @pool() { ... }` needs no ';'.
	test::eq(body("fn int f() => 1 + 2;"), "{(RETURN (+ 1 2))}");
	test::eq(body("fn void f() => @pool() { g(); }\nfn void h() {}"), "{(CALL @pool {(CALL g)})}");
	test::eq(body("fn int f() => 1 fn void h() {}"), " ! Expected ';' @15");
}

fn void statements() @test => @pool()
{
	test::eq(body(`fn void f() {
	int a, b;
	int* p = &a;
	var v = 2;
	const C = 3;
	static int s @noinit;
	List{int} l;
	;
}`), "{(DECLARE int a int b) (DECLARE int* p=(& a)) (DECLARE v=2) (DECLARE C=3) (DECLARE int s) (DECLARE List{int} l) (NOP)}");
	test::eq(body(`fn void f() {
	if (x > 0) { return; } else if (y) { x++; }
	if (try n = next() && n > 0) n--;
	if (catch err = foo(), bar()) return err~;
	if (int i = 0, i < 3) {}
}`), "{(IF (> x 0) {(RETURN)} (IF y {(post++ x)})) (IF (&& (TRY n=(CALL next)) (> n 0)) (post-- n)) "
		"(IF (CATCH (CALL foo) (CALL bar) err) (RETURN (post~ err))) (IF (LIST (DECL int i=0) (< i 3)) {})}");
	test::eq(body(`fn void f() {
	while LOOP: (true) { break LOOP; continue; }
	do { x--; } while (x);
	do { x--; };
	for (int i = 0, int j = 0; i < 10; i++, j++) {}
	for (;;) {}
	foreach (i, &v : list) {}
	foreach_r (int k : list) {}
}`), "{(WHILE LOOP true {(BREAK LOOP) (CONTINUE)}) (DO x {(post-- x)}) (DO {(post-- x)}) "
		"(FOR (LIST (DECL int i=0) (DECL int j=0)) (< i 10) (LIST (post++ i) (post++ j)) {}) (FOR {}) "
		"(FOREACH list i &v {}) (FOREACH foreach_r list int k {})}");
	test::eq(body(`fn void f() {
	switch (x)
	{
		case 1:
		case 2..3:
			foo();
			break;
		case int:
			nextcase 1;
		default:
			nextcase default;
	}
	switch { case a > 0: nextcase OUTER: 2; }
}`), "{(SWITCH x (CASE case 1) (CASE case (.. 2 3) (CALL foo) (BREAK)) (CASE case int (NEXTCASE 1)) (DEFAULT default (NEXTCASE default))) "
		"(SWITCH (CASE case (> a 0) (NEXTCASE OUTER 2)))}");
	test::eq(body(`fn void f() {
	defer (catch err) io::printn(err);
	defer try x = 0;
	defer { free(p); }
	assert(x > 0, "x is %d", x);
	asm { nop; }
	return x;
}`), "{(DEFER catch err (CALL io::printn err)) (DEFER try (= x 0)) (DEFER {(CALL free p)}) "
		"(ASSERT (> x 0) \"x is %d\" x) (ASM) (RETURN x)}");
}

fn void compile_time_statements() @test => @pool()
{
	test::eq(body(`macro m(#x)
{
	$if $defined(#x):
		$echo "a";
	$else
		$error "b", 1;
	$endif
	$for var $i = 0; $i < 3; $i++:
		$assert $i < 3 : "small", $i;
	$endfor
	$foreach $k, $v : $Type::members:
	$endforeach
	$switch $Type:
		$case int:
			return 1;
		$default:
	$endswitch
	$Type = int;
	$expand("x");
}`), "{(CT_IF ($defined #x) {(CT_ECHO \"a\")} {(CT_ERROR \"b\" 1)}) "
		"(CT_FOR (DECL $i=0) (< $i 3) (post++ $i) {(CT_ASSERT (< $i 3) \"small\" $i)}) "
		"(CT_FOREACH (TYPE_PROPERTY members $Type) $k $v {}) "
		"(CT_SWITCH $Type (CASE $case int (RETURN 1)) (DEFAULT $default)) (= $Type int) (CT_EXPAND \"x\")}");
	test::eq(body("macro m() { $if 1: x(); }\nfn void g() {}"), "{} ! Expected '$endif' for '$if' @12");
}

fn void initializers_and_default_values() @test => @pool()
{
	syntax::Ast* ast = syntax::parse(`
int a = 1 + 2;
const B = { 1, 2 };
alias c = foo::bar{int};
enum Color : (int rgb) { RED { 0xff0000 } }
constset Flags : int { A = 1 << 0 }
fn void f(int x = 3 * 4) {}`);
	defer ast.free();
	test::eq(ast.errors.len(), 0);
	DString s;
	s.tinit();
	dump_expr(&s, ast, ast.decls[0].init);
	dump_expr(&s, ast, ast.decls[1].init);
	dump_expr(&s, ast, ast.decls[2].init);
	dump_expr(&s, ast, ast.decls[3].children[0].init);
	dump_expr(&s, ast, ast.decls[4].children[0].init);
	dump_expr(&s, ast, ast.decls[5].params[0].init);
	test::eq(s.str_view(), "(+ 1 2)(INITIALIZER 1 2)(GENERIC foo::bar int)(INITIALIZER 0xff0000)(<< 1 0)(* 3 4)");
}

fn void recovers_inside_bodies() @test => @pool()
{
	// One error per broken statement; the statements around it are kept.
	test::eq(body(`fn void f()
{
	int a = ;
	a = 1;
	foo(;
	if (a +) { b(); }
	for (int i = 0; i <; i++) { b(); }
	c();
}
fn void g() {}`), "{(= a 1) (CALL c)} ! An expression was expected. @23 ! Expected an ending ')'. Did you forget a ')' before this ';'? @38 "
		"! An expression was expected. @48 ! An expression was expected. @79");
	// An unclosed block is reported once, and the next declaration is kept.
	test::eq(outline("fn void f() {\n\tif (x) {\n\t\tfoo();\nfn void g() {}"), "FUNC f FUNC g ! This bracket is never closed. @22");
	test::eq(outline("fn void f() {\n\tfoo(1,\nfn void g() {}"), "FUNC f FUNC g ! Expected '('. @30");
}
