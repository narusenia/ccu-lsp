module csq::syntax::parser_test;
import std::io, csq::syntax;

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
	test::eq(ast.text(doc.requires[0]), `a > 0, b > 0 : "positive"`);
	test::eq(ast.text(doc.ensures[0]), "return > a");
	test::eq(ast.text(doc.returns), `"The sum"`);
	test::eq(doc.pure, true);
	test::eq(f.span.start, 0u);
}

fn void recovers_at_the_next_declaration() @test => @pool()
{
	// A broken signature, a broken global and an unclosed body.
	test::eq(outline("fn void a(,) {}\nint 5;\nfn void b() {\n  x = 1;\nstruct Foo { int x; }\nfn void c() {}"),
		"FUNC a FUNC b STRUCT Foo FUNC c ! Expected a parameter. @10 ! The name of a global variable was expected here @20 ! This bracket is never closed. @35");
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
