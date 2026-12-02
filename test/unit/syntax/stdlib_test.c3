module ccu::syntax::stdlib_test;
import std::io, std::os::env, ccu::syntax;

<*
 Regression test (REQ-CORE-001, REQ-OPS-003): every file of the standard library
 in CCU_STDLIB parses without syntax errors. `mise run test` sets CCU_STDLIB.
*>
fn void stdlib_parses_without_errors() @test => @pool()
{
	String? root = env::tget_var("CCU_STDLIB");
	if (catch root)
	{
		io::eprintn("CCU_STDLIB is not set: skipping the stdlib parse test");
		return;
	}
	PathList files = path::ls(tmem, path::tnew(root)!!, no_dirs: true, mask: "*.c3", recursive: true)!!;
	test::ne(files.len(), 0);
	sz failures;
	foreach (rel : files)
	{
		Path file = path::tnew(root)!!.tappend(rel)!!;
		String src = (String)file::load_temp(file)!!;
		syntax::Ast* ast = syntax::parse(src);
		foreach (e : ast.errors)
		{
			failures++;
			io::eprintfn("%s:%d: %s", rel, line_of(src, e.start), e.message);
		}
		ast.free();
	}
	test::eq(failures, 0);
}

fn sz line_of(String src, uint offset)
{
	sz line = 1;
	foreach (c : src[:offset]) if (c == '\n') line++;
	return line;
}
