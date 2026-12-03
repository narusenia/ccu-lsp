module ccu::protocol;
import std::io, libc, std::os::win32, std::os::process, std::os::env, std::time, std::thread, std::thread::channel;
import std::encoding::json, std::collections::object, std::collections::list;
import ccu::lsp, ccu::index;

// Protocol test runner (REQ-OPS-003): starts the server binary once per case file and replays
// the scripted exchange over its stdin and stdout.
//
// Case files (test/protocol/cases/*.case), one directive per line:
//   # comment                 ignored, as are blank lines
//   requires c3c              skip the case when `c3c` is not on PATH
//   env NAME=VALUE            set an environment variable for the server (any line of the case)
//   stderr TEXT               after the server exits, its stderr must contain TEXT
//   > {json}                  send the message (the runner adds Content-Length framing)
//   < {json pattern}          wait up to TIMEOUT_MS for a message that `matches` the pattern;
//                             other messages before it are skipped
// `$ROOT` (the current directory), `$FIXTURES` ($ROOT/test/fixtures) and `$STDLIB` (CCU_STDLIB)
// are expanded in `>`, `<` and `stderr` lines; after `file://` they are percent-encoded into a URI.
// After the last line the runner sends shutdown and exit and expects exit code 0.
// stdout must hold only LSP messages: a header line other than Content-Length or Content-Type
// fails the case (REQ-OPS-002).
// The server's stderr goes to build/protocol/<case>.stderr.
//
// Usage: ccu-protocol-test <server binary> <case file>...
// Run from the repository root; CCU_STDLIB names the standard library for `$STDLIB`.

const long TIMEOUT_MS = 5000;
const String SHUTDOWN_ID = "ccu-protocol-shutdown";
const String LOG_DIR = "build/protocol";

enum Outcome
{
	PASS,
	FAIL,
	SKIP,
}

struct Vars
{
	String[3] names;
	String[3] values;
	bool has_c3c;
}

alias Inbox = UnboundedChannel{String};

excuse NON_LSP_OUTPUT;

struct Session
{
	Process proc;
	File out;
	Inbox* inbox;   // bodies read from the server's stdout, heap
	Thread reader;
	String name;
	fault stdout_error;   // set by the reader when stdout is not a clean LSP stream
}

fn int main(String[] args)
{
	if (args.len < 3)
	{
		io::eprintn("usage: ccu-protocol-test <server binary> <case file>...");
		return 2;
	}
	// Normalized: Windows paths get `/` separators, which JSON strings can hold unescaped.
	String root = index::normalize_path(mem, (String)path::tcwd()!!);
	defer root.free(mem);
	Vars vars = {
		.names = { "$ROOT", "$FIXTURES", "$STDLIB" },
		.values = { root, string::format(mem, "%s/test/fixtures", root), index::normalize_path(mem, env::tget_var("CCU_STDLIB") ?? "") },
		.has_c3c = (process::run({ "c3c", "--version" }, INHERIT_ENV) ?? 1) == 0,
	};
	(void)path::mkdir(LOG_DIR, recursive: true);
	int[Outcome::len] counts;
	Clock clock = clock::now();
	foreach (case_path : args[2..])
	{
		@pool()
		{
			counts[run_case(args[1], case_path, &vars).ordinal]++;
		};
	}
	io::printfn("protocol: %d passed, %d failed, %d skipped in %d ms", counts[Outcome.PASS.ordinal], counts[Outcome.FAIL.ordinal], counts[Outcome.SKIP.ordinal], clock.mark().to_ms());
	return counts[Outcome.FAIL.ordinal] ? 1 : 0;
}

<*
 Runs one case file and prints its result. Temp allocations: call inside @pool.
*>
fn Outcome run_case(String server, String case_path, Vars* vars)
{
	String name = case_path.file_tbasename() ?? case_path;
	char[]? data = file::load_temp(case_path);
	if (catch err = data) return fail(name, "cannot read %s: %s", case_path, err);
	String[] lines = ((String)data).tsplit("\n");
	foreach (line : lines)
	{
		if (line.trim() == "requires c3c" && !vars.has_c3c)
		{
			io::printfn("SKIP %s (c3c not found)", name);
			return SKIP;
		}
	}

	List{String} env_names;
	env_names.tinit();
	foreach (line : lines)
	{
		String l = line.trim();
		if (!l.starts_with("env ")) continue;
		String[] kv = l["env ".len..].trim().tsplit("=", max: 2);
		if (kv.len != 2) return fail(name, "malformed `%s`", l);
		env::set_var(kv[0], kv[1]);
		env_names.push(kv[0]);
	}
	String log_path = string::tformat("%s/%s.stderr", LOG_DIR, name);
	File? log = file::open(log_path, "w");
	if (catch err = log) return fail(name, "cannot create %s: %s", log_path, err);
	$if env::WIN32:
		process::RawFd log_fd = (process::RawFd)(uptr)win32::_get_osfhandle(libc::fileno(log.file));
	$else
		process::RawFd log_fd = libc::fileno(log.file);
	$endif
	Process? proc = process::spawn({ server }, INHERIT_ENV, err: process::bind(log_fd));
	(void)log.close();
	foreach (n : env_names) env::clear_var(n);
	if (catch err = proc) return fail(name, "cannot start %s: %s", server, err);
	Session s = { .proc = proc, .out = proc.stdout(), .inbox = channel::create_unbounded{String}(mem)!!, .name = name };
	s.reader.create(&read_loop, &s)!!;
	Outcome result = s.replay(lines, vars);
	s.stop(result == PASS);
	if (result == PASS && s.stdout_error) result = fail(name, "stdout: %s", s.stdout_error);
	if (result == PASS) result = check_stderr(name, lines, log_path, vars);
	switch (result)
	{
		case PASS: io::printfn("PASS %s", name);
		default: io::printfn("     server stderr: %s", log_path);
	}
	return result;
}

fn Outcome Session.replay(&self, String[] lines, Vars* vars)
{
	foreach (i, raw : lines)
	{
		String line = raw.trim();
		if (!line.len || line[0] == '#' || line == "requires c3c" || line.starts_with("env ") || line.starts_with("stderr ")) continue;
		if (line[0] != '>' && line[0] != '<') return fail(self.name, "line %d: expected `>`, `<`, `#` or `requires c3c`", i + 1);
		String? text = expand(line[1..].trim(), vars);
		if (catch text) return fail(self.name, "line %d: $STDLIB is used but CCU_STDLIB is not set", i + 1);
		Object*? msg = json::tparse(text, JSON);
		if (catch err = msg) return fail(self.name, "line %d: invalid JSON (%s): %s", i + 1, err, text);
		if (line[0] == '>')
		{
			if (catch err = self.send(text)) return fail(self.name, "line %d: cannot write to the server: %s", i + 1, err);
		}
		else if (!self.expect(msg, i + 1))
		{
			return FAIL;
		}
	}
	// Every case ends with a clean shutdown: reply null, then exit code 0.
	(void)self.send(string::tformat(`{"jsonrpc":"2.0","id":"%s","method":"shutdown"}`, SHUTDOWN_ID));
	if (!self.expect(json::tparse(string::tformat(`{"id":"%s","result":null}`, SHUTDOWN_ID))!!, 0)) return FAIL;
	(void)self.send(`{"jsonrpc":"2.0","method":"exit"}`);
	Clock clock = clock::now();
	while (self.proc.is_running() ?? false)
	{
		if (clock.to_now().to_ms() > TIMEOUT_MS) return fail(self.name, "the server did not exit within %d ms after `exit`", TIMEOUT_MS);
		thread::sleep_ms(5);
	}
	$if env::WIN32:
		CInt code = self.proc.join() ?? -1;
	$else
		CInt code = self.proc.return_status;
	$endif
	if (code != 0) return fail(self.name, "the server exited with code %d after shutdown and exit", code);
	return PASS;
}

fn void? Session.send(&self, String body)
{
	self.proc.write_stdin(string::tformat("Content-Length: %d\r\n\r\n%s", body.len, body))!;
}

<*
 Waits for a message that matches `pattern`, skipping the others. Prints the failure.
 @param line : "Script line for the failure message; 0 for the final shutdown"
*>
fn bool Session.expect(&self, Object* pattern, sz line)
{
	List{String} seen;
	seen.tinit();
	Clock clock = clock::now();
	while (true)
	{
		String? body = self.inbox.try_pop();
		String why;
		if (catch err = body)
		{
			if (err != thread::CHANNEL_CLOSED && clock.to_now().to_ms() <= TIMEOUT_MS)
			{
				thread::sleep_ms(5);
				continue;
			}
			why = err == thread::CHANNEL_CLOSED ? "the server closed stdout" : string::tformat("timed out after %d ms", TIMEOUT_MS);
			if (self.stdout_error) why = string::tformat("stdout: %s", self.stdout_error);
		}
		else
		{
			String text = body.tcopy();
			body.free(mem);
			Object* msg = json::tparse(text, JSON) ?? null;
			if (msg && matches(pattern, msg)) return true;
			seen.push(text);
			// The response to the expected request id came and differs: no need to wait.
			Object* id = pattern.is_map() ? pattern.get("id") ?? null : null;
			Object* got = msg ? msg.get("id") ?? null : null;
			if (!id || !got || !matches(id, got)) continue;
			why = "the response differs";
		}
		String where = line ? string::tformat("line %d", line) : "shutdown";
		fail(self.name, "%s: %s; expected %s", where, why, pattern);
		io::printfn("     received %d message(s) since the previous expectation:", seen.len());
		foreach (m : seen) io::printfn("       %s", m.len > 400 ? m[:400].tconcat("...") : m);
		return false;
	}
}

<*
 Kills the server unless it already exited, then joins the reader and frees the session.
*>
fn void Session.stop(&self, bool exited)
{
	if (!exited)
	{
		(void)self.proc.terminate();
		(void)self.proc.join();
	}
	(void)self.reader.join();   // the reader ends at end of stdout
	while (try body = self.inbox.try_pop()) body.free(mem);
	self.inbox.destroy();
	self.proc.destroy();
}

fn int read_loop(void* arg)
{
	Session* s = arg;
	defer s.inbox.close();
	@pool_init(mem, 64 * 1024)
	{
		while (true)
		{
			String? body = read_strict(mem, &s.out);
			if (catch err = body)
			{
				if (err != io::EOF) s.stdout_error = err;
				return 0;
			}
			if (catch s.inbox.push(body))
			{
				body.free(mem);
				return 0;
			}
		}
	};
}

<*
 Like lsp::read_message, but any header other than Content-Length and Content-Type is
 NON_LSP_OUTPUT: the server wrote something else to stdout.
*>
fn String? read_strict(Allocator alloc, File* in)
{
	sz len = -1;
	@pool()
	{
		while (true)
		{
			String line = io::treadline(in)!;
			if (line.len == 0) break;
			if (line.starts_with("Content-Type:")) continue;
			if (!line.starts_with("Content-Length:")) return NON_LSP_OUTPUT~;
			len = (sz)line["Content-Length:".len..].trim().to_long()!;
		}
	};
	if (len < 0) return NON_LSP_OUTPUT~;
	char[] body = alloc::alloc_array(alloc, char, len);
	if (catch err = io::read_all(in, body))
	{
		alloc::free(alloc, body);
		return err~;
	}
	return (String)body;
}

<*
 Checks the `stderr TEXT` lines against the server's stderr log. Temp allocations: call inside @pool.
*>
fn Outcome check_stderr(String name, String[] lines, String log_path, Vars* vars)
{
	String log = (String)file::load_temp(log_path) ?? "";
	foreach (line : lines)
	{
		String l = line.trim();
		if (!l.starts_with("stderr ")) continue;
		String text = expand(l["stderr ".len..].trim(), vars) ?? l;
		if (!log.contains(text)) return fail(name, "stderr does not contain `%s`; see %s", text, log_path);
	}
	return PASS;
}

<*
 True when `value` contains `pattern`: objects match when every pattern key matches,
 arrays when every pattern element matches some element (`[]` matches only an empty array),
 everything else by equality (numbers compared as numbers).
*>
fn bool matches(Object* pattern, Object* value)
{
	if (pattern.is_null() || value.is_null()) return pattern.is_null() && value.is_null();
	if (pattern.is_array())
	{
		if (!value.is_array()) return false;
		if (!pattern.get_len()) return !value.get_len();
		for (sz i = 0; i < pattern.get_len(); i++)
		{
			bool found;
			for (sz j = 0; !found && j < value.get_len(); j++) found = matches(pattern.get_at(i), value.get_at(j));
			if (!found) return false;
		}
		return true;
	}
	if (pattern.is_map())
	{
		if (!value.is_map()) return false;
		bool ok = true;
		pattern.@each_entry(; String key, Object* p)
		{
			if (ok)
			{
				Object* v = value.get(key) ?? null;
				ok = v && matches(p, v);
			}
		};
		return ok;
	}
	if (pattern.is_string()) return value.is_string() && value.s == pattern.s;
	if (pattern.is_bool()) return value.is_bool() && value.b == pattern.b;
	double? v = number(value);
	if (catch v) return false;
	return number(pattern)!! == v;
}

fn double? number(Object* o)
{
	if (o.is_int()) return (double)o.i;
	if (o.is_float()) return o.f;
	return NOT_FOUND~;
}

<*
 Replaces the placeholders; right after `file://` a value is percent-encoded as a URI path.
 shortcut: values are inserted into JSON strings unescaped; fine while paths hold no `"` or `\`.
*>
fn String? expand(String s, Vars* vars)
{
	DString out;
	out.tinit();
	for (sz i = 0; i < s.len; i++)
	{
		bool replaced;
		foreach (k, name : vars.names)
		{
			if (!s[i..].starts_with(name)) continue;
			String value = vars.values[k];
			if (!value.len) return NOT_FOUND~;
			if (out.str_view().ends_with("file://")) value = index::path_to_uri(tmem, value)["file://".len..];
			out.append(value);
			i += name.len - 1;
			replaced = true;
			break;
		}
		if (!replaced) out.append_char(s[i]);
	}
	return out.str_view();
}

fn Outcome fail(String name, String fmt, args...)
{
	io::printfn("FAIL %s: %s", name, string::tformat(fmt, ...args));
	return FAIL;
}
