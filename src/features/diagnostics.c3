module ccu::features;
import std::io, std::collections::list, std::collections::object, ccu::lsp, ccu::index, ccu::project;

<*
 Publishes the own parser's syntax errors for `doc` (REQ-CORE-002) and the names that resolve
 to nothing (REQ-PROJ-005), or an empty list for a closed document (`doc` null).
*>
fn void publish_syntax_errors(String uri, index::Document* doc)
{
	@pool()
	{
		Object* list = object::new_array(tmem);
		if (doc)
		{
			foreach (e : doc.ast.errors)
			{
				list.push_object(diagnostic(doc.text, e.start, (sz)e.start + e.len, 1, e.message));
			}
			foreach (u : index::unresolved(doc.source.uri, doc.ast))
			{
				list.push_object(diagnostic(doc.text, u.span.start, u.span.end(), 1, u.message));
			}
		}
		publish(uri, doc, list);
	};
}

fn void publish(String uri, index::Document* doc, Object* list) @private
{
	if (!lsp::client) return;
	Object* params = object::new_obj(tmem);
	params.set("uri", uri);
	if (doc) params.set("version", doc.version);
	params.set("diagnostics", list);
	if (catch err = lsp::notify(lsp::client, "textDocument/publishDiagnostics", params))
	{
		lsp::log(ERROR, "publishDiagnostics failed: %s", err);
	}
}

fn Object* diagnostic(String text, sz start, sz end, int severity, String message) @private
{
	Object* d = object::new_obj(tmem);
	d.set("range", range(text, start, end));
	d.set("severity", severity);
	d.set("source", "ccu-lsp");
	d.set("message", message);
	return d;
}

fn Object* range(String text, sz start, sz end) @private
{
	Object* r = object::new_obj(tmem);
	r.set("start", position(text, start));
	r.set("end", position(text, end));
	return r;
}

fn Object* position(String text, sz offset) @private
{
	lsp::Position p = lsp::offset_to_position(text, offset);
	Object* o = object::new_obj(tmem);
	o.set("line", p.line);
	o.set("character", p.character);
	return o;
}

// c3c diagnostics on open and save (REQ-PROJ-003, ADR-0002). Main thread only, except `deliver_c3c`.

String c3c_root;              // heap; "" without a workspace
String c3c_path;              // heap
bool c3c_on_save;
bool c3c_warned;              // the missing-c3c warning was sent
project::Runner c3c_runner;   // the diagnostics thread, started on the first request
List{String} c3c_uris;        // heap: files given c3c diagnostics by the last run
String c3c_trigger;           // heap: the file whose open or save started the latest run

<*
 Sets up compiler diagnostics from the configuration (REQ-OPS-001). `root` may be "".
*>
fn void configure_c3c(String root, String path, bool on_save)
{
	stop_c3c();
	c3c_root = root.copy(mem);
	c3c_path = path.copy(mem);
	c3c_on_save = on_save;
	c3c_uris.init(mem);
}

<*
 Kills a running c3c and stops the diagnostics thread; frees the state. Runs at `exit`.
*>
fn void stop_c3c()
{
	c3c_runner.stop();
	c3c_root.free(mem);
	c3c_path.free(mem);
	c3c_trigger.free(mem);
	foreach (u : c3c_uris) u.free(mem);
	c3c_uris.free();
	// String.free leaves "", which is not null: reset so a second stop frees nothing.
	c3c_root = {};
	c3c_path = {};
	c3c_trigger = {};
	c3c_warned = false;
}

<*
 Starts a c3c run for the workspace after `uri` was opened or saved; a running one is killed.
 With `<root>/project.json`: `c3c build -C --lsp --path <root>`, else `c3c compile -C --lsp <file>`.
*>
fn void request_c3c(String uri)
{
	if (!c3c_on_save || !c3c_path.len) return;
	if (!c3c_runner.started)
	{
		if (catch err = c3c_runner.start(mem, &deliver_c3c)) return lsp::log(ERROR, "cannot start the diagnostics thread: %s", err);
	}
	@pool()
	{
		if (c3c_root.len && file::is_file(string::tformat("%s/project.json", c3c_root)))
		{
			c3c_runner.request({ c3c_path, "build", "-C", "--lsp", "--path", c3c_root });
		}
		else
		{
			c3c_runner.request({ c3c_path, "compile", "-C", "--lsp", index::uri_to_path(tmem, uri) });
		}
	};
	c3c_trigger.free(mem);
	c3c_trigger = uri.copy(mem);
}

<*
 Runs on the diagnostics thread: hands the result to the main thread.
*>
fn void deliver_c3c(project::RunResult* result) => lsp::post(&c3c_finished, result);

fn void c3c_finished(void* data, bool run)
{
	project::RunResult* result = data;
	defer result.free();
	if (!run) return;
	if (result.error)
	{
		if (c3c_warned) return;
		c3c_warned = true;
		return lsp::log(WARN, "cannot run '%s' (%s): compiler diagnostics are off", c3c_path, result.error);
	}
	List{project::CompilerError}? errors = project::parse_lsp_output(tmem, result.output);
	if (catch errors)
	{
		String first = result.output.tsplit("\n")[0];
		return lsp::log(WARN, "c3c checked nothing: %s", first.len ? first : "no output");
	}
	publish_compiler_errors(errors.array_view());
}

<*
 Publishes the compiler errors by file. They replace the own syntax errors of those files and
 of the file that started the run; files with compiler errors only in the previous run get
 their own syntax errors back (empty when closed).
*>
fn void publish_compiler_errors(project::CompilerError[] errors)
{
	List{String} uris;
	uris.init(mem);
	String[] error_uris = alloc::alloc_array(tmem, String, errors.len);
	foreach (i, e : errors)
	{
		error_uris[i] = index::path_to_uri(tmem, e.path);
		if (!contains(uris.array_view(), error_uris[i])) uris.push(error_uris[i].copy(mem));
	}
	if (c3c_trigger.len && !contains(uris.array_view(), c3c_trigger)) uris.push(c3c_trigger.copy(mem));
	foreach (uri : uris)
	{
		index::Document* doc = index::get_document(uri) ?? null;
		String text = doc ? doc.text : (String)file::load_temp(index::uri_to_path(tmem, uri)) ?? "";
		Object* list = object::new_array(tmem);
		foreach (i, e : errors)
		{
			if (error_uris[i] != uri) continue;
			sz start = line_col_offset(text, e.line, e.col);
			list.push_object(diagnostic(text, start, token_end(text, start), e.severity, e.message));
		}
		publish(uri, doc, list);
	}
	foreach (old : c3c_uris)
	{
		if (!contains(uris.array_view(), old)) publish_syntax_errors(old, index::get_document(old) ?? null);
		old.free(mem);
	}
	c3c_uris.free();
	c3c_uris = uris;
}

fn bool contains(String[] list, String s) @private
{
	foreach (x : list) if (x == s) return true;
	return false;
}

<*
 The byte offset of a c3c position (1-based line, 1-based byte column), clamped to the line.
*>
fn sz line_col_offset(String text, long line, long col)
{
	sz start = 0;
	for (long l = 1; l < line; l++)
	{
		sz? nl = text[start..].index_of_char('\n');
		if (catch nl) return text.len;
		start += nl + 1;
	}
	sz end = start + (text[start..].index_of_char('\n') ?? (text.len - start));
	if (end > start && text[end - 1] == '\r') end--;
	if (col < 1) return start;
	return col - 1 > end - start ? end : start + (sz)(col - 1);
}

<*
 The end of the identifier at `offset`, else of the one character there (c3c gives no length).
*>
fn sz token_end(String text, sz offset)
{
	sz i = offset;
	while (i < text.len && is_ident_char(text[i])) i++;
	if (i > offset || i == text.len || text[i] == '\n' || text[i] == '\r') return i;
	i++;
	while (i < text.len && text[i] >= 0x80 && text[i] < 0xC0) i++;
	return i;
}

fn bool is_ident_char(char c) @private
{
	return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_' || c == '$' || c == '@' || c == '#';
}
