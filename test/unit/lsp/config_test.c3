module ccu::lsp::config_test @test;
import std::encoding::json, std::collections::object, ccu::lsp;

fn void defaults_without_options()
{
	lsp::Config c = lsp::parse_config(mem, null);
	defer c.free(mem);
	test::eq(c.c3c_path, "c3c");
	test::eq(c.stdlib_path, "");
	test::@check(c.diagnostics_on_save);
	test::eq(c.log_level, lsp::LogLevel.INFO);
}

fn void set_keys_override_defaults()
{
	@pool()
	{
		Object* o = json::tparse(`{"c3cPath":"/x/c3c","stdlibPath":"/s","logLevel":"debug","diagnostics":{"onSave":false}}`)!!;
		lsp::Config c = lsp::parse_config(mem, o);
		defer c.free(mem);
		test::eq(c.c3c_path, "/x/c3c");
		test::eq(c.stdlib_path, "/s");
		test::@check(!c.diagnostics_on_save);
		test::eq(c.log_level, lsp::LogLevel.DEBUG);
	};
}

fn void bad_keys_are_ignored()
{
	@pool()
	{
		Object* o = json::tparse(`{"c3cPath":1,"logLevel":"loud","extra":true,"diagnostics":{"onSave":"no","x":1}}`)!!;
		lsp::Config c = lsp::parse_config(mem, o);
		defer c.free(mem);
		test::eq(c.c3c_path, "c3c");
		test::@check(c.diagnostics_on_save);
		test::eq(c.log_level, lsp::LogLevel.INFO);
	};
}
