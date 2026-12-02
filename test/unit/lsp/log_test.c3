module csq::lsp::log_test @test;
import csq::lsp;

fn void parses_levels()
{
	test::eq(lsp::parse_log_level("debug")!!, lsp::LogLevel.DEBUG);
	test::eq(lsp::parse_log_level("error")!!, lsp::LogLevel.ERROR);
	test::@error(lsp::parse_log_level("verbose"), NOT_FOUND);
}

fn void env_level_wins_over_config()
{
	lsp::log_level = INFO;
	lsp::log_level_from_env = true;
	lsp::log_set_level(ERROR);
	test::eq(lsp::log_level, lsp::LogLevel.INFO);
	lsp::log_level_from_env = false;
	lsp::log_set_level(DEBUG);
	test::eq(lsp::log_level, lsp::LogLevel.DEBUG);
	lsp::log_level = INFO;
}
