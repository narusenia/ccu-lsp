module ccu::project::c3c_test;
import std::io, std::os::process, std::time, std::thread, std::thread::channel, std::collections::list, ccu::project;

// Captured from c3c 0.8.6 (`build -C --lsp` and `compile -C --lsp`); only the directories are shortened.
const String BUILD_OUTPUT = `> BEGINLSP
> LSPERR|error|"/tmp/p1/src/main.c3"|7|13|"It is not possible to cast 'int' to 'String'."
> ENDLSP-ERROR
`;
const String WARN_OUTPUT = `> BEGINLSP
> LSPERR|error|"/tmp/single/d.c3"|5|29|"You cannot cast 'String' to 'int'."
> LSPERR|warn|"/tmp/single/d.c3"|7|15|"'old' is deprecated."
> ENDLSP-ERROR
`;
const String LEXER_OUTPUT = `> BEGINLSP
> LSPERR|error|"/tmp/single/a.c3"|4|9|"The 0xc3 character may not be placed outside of a string or comment, did you forget a \" somewhere?"
`;
const String MISSING_FILE_OUTPUT = "> BEGINLSP\nFailed to resolve nope.c3\n";

fn void parses_lsperr_lines() @test
{
	List{project::CompilerError} errs = project::parse_lsp_output(mem, BUILD_OUTPUT)!!;
	defer project::free_compiler_errors(mem, &errs);
	test::eq(errs.len(), 1);
	test::eq(errs[0].path, "/tmp/p1/src/main.c3");
	test::eq(errs[0].line, 7);
	test::eq(errs[0].col, 13);
	test::eq(errs[0].severity, 1);
	test::eq(errs[0].message, "It is not possible to cast 'int' to 'String'.");
}

fn void parses_warnings_and_escapes() @test
{
	List{project::CompilerError} errs = project::parse_lsp_output(mem, WARN_OUTPUT)!!;
	defer project::free_compiler_errors(mem, &errs);
	test::eq(errs.len(), 2);
	test::eq(errs[1].severity, 2);
	test::eq(errs[1].line, 7);
	List{project::CompilerError} lex = project::parse_lsp_output(mem, LEXER_OUTPUT)!!;
	defer project::free_compiler_errors(mem, &lex);
	test::eq(lex.len(), 1);
	test::@check(lex[0].message.ends_with(`forget a " somewhere?`));
	List{project::CompilerError} odd = project::parse_lsp_output(mem,
		`> BEGINLSP` "\n" `> LSPERR|note|"/a\x7cb"|1|1|"tab\there \\ x"` "\n" `> LSPERR|fatal|"/a"|1|1|"m"` "\n" `> LSPERR|error|"/a"|x|1|"m"`)!!;
	defer project::free_compiler_errors(mem, &odd);
	test::eq(odd.len(), 1);
	test::eq(odd[0].path, "/a|b");
	test::eq(odd[0].message, "tab\there \\ x");
	test::eq(odd[0].severity, 3);
}

fn void output_without_diagnostics() @test
{
	List{project::CompilerError} errs = project::parse_lsp_output(mem, MISSING_FILE_OUTPUT)!!;
	test::eq(errs.len(), 0);
	project::free_compiler_errors(mem, &errs);
	test::@error(project::parse_lsp_output(mem, "c3c: command not found\n"), NOT_FOUND);
}

BufferedChannel{project::RunResult*}* results;

fn void deliver(project::RunResult* r)
{
	results.push(r)!!;
}

fn void new_request_kills_the_running_process() @test
{
	results = channel::create_buffered{project::RunResult*}(mem, 4)!!;
	defer results.destroy();
	project::Runner runner;
	runner.start(mem, &deliver)!!;
	// Native commands: on Windows `sh -c "exec ..."` leaves the child holding the output open.
	$if env::WIN32:
		String[] slow = { "ping", "-n", "6", "127.0.0.1" };
		String[] fast = { "cmd", "/c", "echo second" };
	$else
		String[] slow = { "sh", "-c", "exec sleep 5" };
		String[] fast = { "sh", "-c", "echo second" };
	$endif
	Clock start = clock::now();
	runner.request(slow);
	thread::sleep_ms(50);
	runner.request(fast);
	project::RunResult* r = results.pop()!!;
	test::eq(r.output.trim(), "second");
	r.free();
	test::@check(start.mark().to_ms() < 2000);
	runner.request(slow);
	thread::sleep_ms(50);
	runner.stop();   // kills the sleep
	test::@check(start.mark().to_ms() < 2000);
	test::@error(results.try_pop(), thread::CHANNEL_EMPTY);
}

fn void missing_command_reports_an_error() @test
{
	results = channel::create_buffered{project::RunResult*}(mem, 4)!!;
	defer results.destroy();
	project::Runner runner;
	runner.start(mem, &deliver)!!;
	defer runner.stop();
	runner.request({ "/nonexistent/c3c", "build" });
	project::RunResult* r = results.pop()!!;
	test::@check(r.error == process::FAILED_TO_START_PROCESS);
	r.free();
}
