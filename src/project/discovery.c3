module ccu::project;
import std::io, std::os::process, std::os::env, std::encoding::json, std::collections::list, std::collections::object, ccu::index;
import std::compression::zip, ccu::lsp;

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
			if (is_source(rel)) out.push(index::normalize_path(alloc, string::tformat("%s/%s", dir, rel)));   // `rel` has `\` on Windows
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
	String full = index::is_absolute_path(entry) ? entry : string::tformat("%s/%s", root, entry);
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

// --- Libraries (REQ-PROJ-004)

<*
 The sources of the `.c3l` libraries the project depends on: for each name in `dependencies`
 of `<root>/project.json`, the library in `dependency-search-paths` (default: the root) whose
 manifest `provides` it. A directory library is read in place; a zipped one is extracted to
 `<TMPDIR or TEMP>/ccu-lsp/c3l/<file name>` so that go to definition opens real files.
 shortcut: target-level `dependencies` and `--lib` are not read; every source file of a
 library is indexed, not only its manifest `sources`.

 @param [&inout] alloc : "Allocator for the list and its paths"
*>
fn List{String} find_library_sources(Allocator alloc, String root)
{
	List{String} out;
	out.init(alloc);
	@pool() { add_libraries(alloc, root, &out); };
	return out;
}

fn void add_libraries(Allocator alloc, String root, List{String}* out) @private
{
	char[]? text = file::load_temp(string::tformat("%s/project.json", root));
	if (catch text) return;
	Object* project = json::tparse((String)text) ?? null;
	if (!project || !project.is_map()) return;
	List{String} deps = string_list(project, "dependencies");
	if (!deps.len()) return;
	foreach (&d : deps) *d = library_name(*d);
	List{String} dirs = string_list(project, "dependency-search-paths");
	if (!dirs.len()) dirs.push(".");
	foreach (dir : dirs)
	{
		String full = index::is_absolute_path(dir) ? dir : string::tformat("%s/%s", root, dir);
		Path? base = path::tnew(full);
		if (catch base) continue;
		PathList? entries = path::ls(tmem, base);
		if (catch entries) continue;
		foreach (name : entries)
		{
			if (((String)name).ends_with(".c3l")) add_library(alloc, string::tformat("%s/%s", full, name), deps.array_view(), out);
		}
	}
}

<*
 The strings of array `key` of `obj`; non-strings are skipped. Temp allocated.
*>
fn List{String} string_list(Object* obj, String key) @private
{
	List{String} out;
	out.tinit();
	Object* arr = obj.get(key) ?? null;
	if (!arr || !arr.is_array()) return out;
	for (sz i = 0; i < arr.get_len(); i++)
	{
		if (try s = arr.get_string_at(i)) out.push(s);
	}
	return out;
}

<*
 The library name of a dependency entry `[<url>:]<ns>/<name>[@<ver>][:<sha256>]`, as c3c uses it.
*>
fn String library_name(String entry)
{
	String s = entry;
	if (try i = s.rindex_of_char('/')) s = s[i + 1..];
	if (try i = s.index_of_char('@')) s = s[:i];
	if (try i = s.index_of_char(':')) s = s[:i];
	return s;
}

fn void add_library(Allocator alloc, String lib, String[] deps, List{String}* out) @private
{
	bool is_dir = file::is_dir(lib);
	String? manifest;
	ZipArchive archive;
	if (is_dir)
	{
		manifest = (String)file::load_temp(string::tformat("%s/manifest.json", lib));
	}
	else
	{
		ZipArchive? opened = zip::open(tmem, lib);
		if (catch err = opened) return lsp::log(WARN, "cannot open library %s: %s", lib, err);
		archive = opened;
		manifest = (String)archive.read_file_all(tmem, "manifest.json");
	}
	defer if (!is_dir) (void)archive.close();
	if (catch manifest) return lsp::log(WARN, "library %s has no manifest.json", lib);
	Object* json = json::tparse(manifest) ?? null;
	String provides = json && json.is_map() ? json.get_string("provides") ?? "" : "";
	bool wanted;
	foreach (d : deps) if (d == provides) wanted = true;
	if (!wanted) return;
	if (is_dir) return add_dir(alloc, lib, true, out);
	String tmp = index::normalize_path(tmem, env::tget_var("TMPDIR") ?? env::tget_var("TEMP") ?? "/tmp");   // TEMP on Windows
	String name = index::normalize_path(tmem, lib);
	String dest = string::tformat("%s/ccu-lsp/c3l/%s", tmp.trim_right("/"), name[(name.rindex_of_char('/') ?? -1) + 1..]);
	if (catch err = archive.extract(dest)) return lsp::log(WARN, "cannot extract library %s to %s: %s", lib, dest, err);
	add_dir(alloc, dest, true, out);
}
