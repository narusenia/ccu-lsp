module csq::project;
import std::io, std::os::process, std::encoding::json, std::collections::list, std::collections::object, csq::lsp;

<*
 The value of the `Installed directory` line of `c3c --version` output: a view into `output`.
*>
fn String? installed_dir(String output)
{
	foreach (line : output.tsplit("\n"))
	{
		String rest = line.trim();
		if (!rest.starts_with("Installed directory")) continue;
		rest = rest["Installed directory".len..].trim();
		if (!rest.starts_with(":")) continue;
		rest = rest[1..].trim();
		if (rest.len) return rest;
	}
	return NOT_FOUND~;
}

<*
 The standard library directory (REQ-PROJ-002): `stdlib_path` when set, else
 `<Installed directory>/lib/std` from `c3c_path --version`. Returns "" with a warning
 when c3c cannot be run or its output has no installed directory.

 @param [&inout] alloc : "Allocator for the result"
*>
fn String find_stdlib(Allocator alloc, String c3c_path, String stdlib_path)
{
	if (stdlib_path.len) return stdlib_path.copy(alloc);
	char[4096] buf;
	String? out = process::run_capture_stdout(&buf, { c3c_path, "--version" });
	if (catch err = out)
	{
		lsp::log(WARN, "cannot run '%s --version' (%s): continuing without the standard library", c3c_path, err);
		return "";
	}
	String? dir = installed_dir(out);
	if (catch dir)
	{
		lsp::log(WARN, "'%s --version' printed no installed directory: continuing without the standard library", c3c_path);
		return "";
	}
	return string::format(alloc, "%s/lib/std", dir);
}

fn bool is_source(String name) @inline => name.ends_with(".c3") || name.ends_with(".c3i");

<*
 Appends the `.c3`/`.c3i` files in `dir` (and below it when `recursive`) to `out`.
 Missing directories add nothing.

 @param [&inout] alloc : "Allocator for the paths"
*>
fn void add_dir(Allocator alloc, String dir, bool recursive, List{String}* out)
{
	@pool()
	{
		Path? base = path::tnew(dir);
		if (catch base) return;
		PathList? files = path::ls(tmem, base, no_dirs: true, recursive: recursive);
		if (catch files) return;
		foreach (rel : files)
		{
			if (is_source(rel)) out.push(string::format(alloc, "%s/%s", dir, rel));
		}
	};
}

<*
 The workspace sources (REQ-PROJ-001): the entries of `sources` in `<root>/project.json`,
 or every `.c3`/`.c3i` file under `root` without one. Source entries follow c3c:
 `dir/**` recursive, `dir/*` (or `dir/*.c3`) one directory, a directory recursive, else a file.

 @param [&inout] alloc : "Allocator for the list and its paths"
*>
fn List{String} find_sources(Allocator alloc, String root)
{
	List{String} out;
	out.init(alloc);
	@pool() { add_project(alloc, root, &out); };
	return out;
}

fn void add_project(Allocator alloc, String root, List{String}* out) @private
{
	String project_file = string::tformat("%s/project.json", root);
	if (!file::is_file(project_file))
	{
		add_dir(alloc, root, true, out);
		return;
	}
	char[]? text = file::load_temp(project_file);
	Object* project = json::tparse((String)text) ?? null;
	if (!project || !project.is_map())
	{
		lsp::log(WARN, "%s is not a JSON object: indexing every file under the root", project_file);
		add_dir(alloc, root, true, out);
		return;
	}
	Object* sources = project.get("sources") ?? null;
	if (!sources || !sources.is_array()) return;
	for (sz i = 0; i < sources.get_len(); i++)
	{
		String? entry = sources.get_string_at(i);
		if (catch entry) continue;
		add_entry(alloc, root, entry, out);
	}
}

fn void add_entry(Allocator alloc, String root, String entry, List{String}* out) @private
{
	String full = entry.starts_with("/") ? entry : string::tformat("%s/%s", root, entry);
	if (full.ends_with("/**"))
	{
		add_dir(alloc, full[:full.len - 3], true, out);
	}
	else if (full.ends_with("/*") || full.ends_with("/*.c3") || full.ends_with("/*.c3i"))
	{
		add_dir(alloc, full[:full.rindex_of_char('/')!!], false, out);
	}
	else if (file::is_dir(full))
	{
		add_dir(alloc, full, true, out);
	}
	else if (is_source(full) && file::is_file(full))
	{
		out.push(full.copy(alloc));
	}
}
