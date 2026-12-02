module ccu::project;
import std::io, std::os::process, std::thread, std::collections::list, ccu::lsp;

<*
 One diagnostic line of `c3c -C --lsp` (REQ-PROJ-003).
*>
struct CompilerError
{
	String path;      // as c3c prints it: absolute, symlinks resolved
	long line;        // 1-based
	long col;         // 1-based, in bytes
	int severity;     // LSP DiagnosticSeverity: 1 error, 2 warning, 3 note
	String message;
}

<*
 The diagnostics in the output of `c3c -C --lsp`. c3c writes them to stderr, one per line:
 `> LSPERR|error|"path"|line|col|"message"` (severity error, warn or note), between
 `> BEGINLSP` and `> ENDLSP-OK` / `> ENDLSP-ERROR`; the end line is missing after a lexer
 error. Strings escape `\t \n \\ \" \x7c`. Malformed lines are skipped.

 @param [&inout] alloc : "Allocator for the list and its strings"
 @return? NOT_FOUND : "when the output has no `> BEGINLSP` line: c3c did not check anything"
*>
fn List{CompilerError}? parse_lsp_output(Allocator alloc, String output)
{
	if (!output.starts_with("> BEGINLSP") && !output.contains("\n> BEGINLSP")) return NOT_FOUND~;
	List{CompilerError} out;
	out.init(alloc);
	foreach (line : output.tsplit("\n"))
	{
		if (!line.starts_with("> LSPERR|")) continue;
		if (try e = parse_lsperr(alloc, line["> LSPERR|".len..])) out.push(e);
	}
	return out;
}

fn void free_compiler_errors(Allocator alloc, List{CompilerError}* errors)
{
	foreach (e : errors)
	{
		e.path.free(alloc);
		e.message.free(alloc);
	}
	errors.free();
}

fn CompilerError? parse_lsperr(Allocator alloc, String rest) @private
{
	CompilerError e;
	sz bar = rest.index_of_char('|')!;
	switch (rest[:bar])
	{
		case "error": e.severity = 1;
		case "warn": e.severity = 2;
		case "note": e.severity = 3;
		default: return NOT_FOUND~;
	}
	rest = rest[bar + 1..];
	String path = quoted(&rest)!;
	if (!rest.starts_with("|")) return NOT_FOUND~;
	rest = rest[1..];
	bar = rest.index_of_char('|')!;
	e.line = rest[:bar].to_long()!;
	rest = rest[bar + 1..];
	bar = rest.index_of_char('|')!;
	e.col = rest[:bar].to_long()!;
	rest = rest[bar + 1..];
	String message = quoted(&rest)!;
	e.path = unescape(alloc, path);
	e.message = unescape(alloc, message);
	return e;
}

<*
 The escaped contents of the quoted string at the start of `*rest`; advances past it.
*>
fn String? quoted(String* rest) @private
{
	String s = *rest;
	if (!s.starts_with("\"")) return NOT_FOUND~;
	for (sz i = 1; i < s.len; i++)
	{
		if (s[i] == '\\')
		{
			i++;
			continue;
		}
		if (s[i] != '"') continue;
		*rest = s[i + 1..];
		return s[1:i - 1];
	}
	return NOT_FOUND~;
}

fn String unescape(Allocator alloc, String s) @private
{
	DString out;
	out.init(alloc, s.len);
	for (sz i = 0; i < s.len; i++)
	{
		char c = s[i];
		if (c != '\\' || i + 1 == s.len)
		{
			out.append_char(c);
			continue;
		}
		c = s[++i];
		switch (c)
		{
			case 't': out.append_char('\t');
			case 'n': out.append_char('\n');
			case 'x':
				if (i + 2 < s.len)
				{
					if (try v = s[i + 1:2].to_int(16))
					{
						out.append_char((char)v);
						i += 2;
						break;
					}
				}
				out.append_char('x');
			default: out.append_char(c);   // \\ and \"
		}
	}
	String result = out.copy_str(alloc);
	out.free();
	return result;
}

<*
 The output of one finished c3c run. Allocated with the runner's allocator; free with `free`.
*>
struct RunResult
{
	Allocator alloc;
	String output;   // stdout and stderr together
	fault error;     // set when c3c could not be started
}

fn void RunResult.free(&self)
{
	self.output.free(self.alloc);
	alloc::free(self.alloc, self);
}

<*
 Receives a finished run on the diagnostics thread; takes ownership of `result`.
*>
alias DeliverFn = fn void(RunResult* result);

<*
 The diagnostics thread (ADR-0003): runs one command at a time and hands its output to
 `deliver`. A new request kills the running process; only the last request delivers.
*>
struct Runner
{
	Allocator alloc;
	DeliverFn deliver;
	Thread thread;
	Mutex mu;
	ConditionVariable wake;
	bool started;
	// guarded by mu:
	String[] next;   // command of the next run, owned; empty: none
	bool stopping;
	bool running;    // `proc` is spawned and not yet reaped
	Process proc;
}

<*
 Starts the thread. `alloc` must be usable from any thread (the heap).
*>
fn void? Runner.start(&self, Allocator alloc, DeliverFn deliver)
{
	*self = { .alloc = alloc, .deliver = deliver };
	self.mu.init()!;
	self.wake.init()!;
	self.thread.create(&run_loop, self)!;
	self.started = true;
}

<*
 Runs `command` (copied) once the current run is killed.
*>
fn void Runner.request(&self, String[] command)
{
	String[] copy = alloc::alloc_array(self.alloc, String, command.len);
	foreach (i, arg : command) copy[i] = arg.copy(self.alloc);
	self.mu.@in_lock()
	{
		free_command(self.alloc, self.next);
		self.next = copy;
		if (self.running) (void)self.proc.terminate();
		(void)self.wake.signal();
	};
}

<*
 Kills a running process and joins the thread. Nothing is delivered afterwards.
*>
fn void Runner.stop(&self)
{
	if (!self.started) return;
	self.mu.@in_lock()
	{
		self.stopping = true;
		if (self.running) (void)self.proc.terminate();
		(void)self.wake.signal();
	};
	(void)self.thread.join();
	free_command(self.alloc, self.next);
	self.next = {};
	self.mu.destroy();
	(void)self.wake.destroy();
	self.started = false;
}

fn void free_command(Allocator alloc, String[] command) @private
{
	if (!command.len) return;
	foreach (arg : command) arg.free(alloc);
	alloc::free(alloc, command);
}

fn int run_loop(void* arg) @private
{
	Runner* self = arg;
	lsp::worker_thread = true;
	@pool_init(self.alloc, 16 * 1024)
	{
		while (true)
		{
			self.mu.lock();
			while (!self.next.len && !self.stopping) (void)self.wake.wait(&self.mu);
			if (self.stopping)
			{
				self.mu.unlock();
				return 0;
			}
			String[] command = self.next;
			self.next = {};
			self.mu.unlock();
			RunResult* result = self.run_one(command);
			free_command(self.alloc, command);
			if (result) self.deliver(result);
		}
	};
}

<*
 Runs one command to completion. Returns null when the run was killed by a newer request or by `stop`.
*>
fn RunResult* Runner.run_one(&self, String[] command)
{
	RunResult* result = alloc::new(self.alloc, RunResult, { .alloc = self.alloc });
	Process? proc = process::spawn(command, STDERR_TO_STDOUT | INHERIT_ENV);
	if (catch err = proc)
	{
		result.error = err;
		return result;
	}
	defer proc.destroy();
	self.mu.@in_lock()
	{
		self.proc = proc;
		self.running = true;
		if (self.next.len || self.stopping) (void)self.proc.terminate();
	};
	DString out;
	out.init(self.alloc);
	defer out.free();
	char[4096] buf;
	while (true)
	{
		sz? n = proc.read_stdout(&buf, buf.len);
		if (catch n) break;
		if (!n) break;
		out.append(buf[:n]);
	}
	bool superseded;
	self.mu.@in_lock()
	{
		// Cleared before join reaps the pid, so terminate never hits a reused pid.
		self.running = false;
		superseded = self.next.len || self.stopping;
	};
	int code = proc.join() ?? -1;
	if (lsp::log_enabled(DEBUG)) @pool() { lsp::log(DEBUG, "%s exited with %d", string::join(tmem, command, " "), code); };
	if (superseded)
	{
		result.free();
		return null;
	}
	result.output = out.copy_str(self.alloc);
	return result;
}
