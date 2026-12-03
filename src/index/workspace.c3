module ccu::index;
import std::io, std::collections::list, std::collections::map, ccu::syntax;

<*
 A parsed source: a file read from disk at startup, or an open document.
*>
struct Source
{
	String uri;           // heap
	String path;          // heap; uri_to_path(uri)
	syntax::Ast* ast;     // owned by the Source for disk files, by the Document for open ones
	bool open;            // an open document's
	bool hidden;          // a disk file while an open document of the same path overrides it
}

<*
 A top-level declaration in the index.
*>
struct Symbol
{
	syntax::Decl* decl;
	String mod;           // the declaring module path, in the source's arena; "" before any `module`
	Source* source;
}

List{Source*} sources;                    // zero values would allocate from tmem: init_documents first
HashMap{String, List{Symbol}} symbols;    // by declaration name

fn void init_index() @private
{
	sources.init(mem);
	symbols.init(mem);
}

fn void free_index() @private
{
	foreach (s : sources) free_source(s);
	sources.free();
	sources = {};
	symbols.@each(; String name, List{Symbol} list)
	{
		list.free();
	};
	symbols.free();
	symbols = {};
}

fn void free_source(Source* s) @private
{
	if (!s.open) s.ast.free();
	s.uri.free(mem);
	s.path.free(mem);
	free(s);
}

fn bool is_indexed(syntax::Decl* d) @inline @private
{
	switch (d.kind)
	{
		case MODULE:
		case IMPORT:
		case CT_DIRECTIVE:
			return false;
		default:
			return d.name.len > 0;
	}
}

fn void add_symbols(Source* s) @private
{
	String mod = "";
	foreach (d : s.ast.decls)
	{
		if (d.kind == MODULE) mod = d.name;
		if (!is_indexed(d)) continue;
		List{Symbol}* list = symbols.get_ref(d.name) ?? null;
		if (!list)
		{
			symbols.set(d.name, {});
			list = symbols.get_ref(d.name)!!;
			list.init(mem, 4);
		}
		list.push({ d, mod, s });
	}
}

fn void remove_symbols(Source* s) @private
{
	foreach (d : s.ast.decls)
	{
		if (!is_indexed(d)) continue;
		List{Symbol}* list = symbols.get_ref(d.name) ?? null;
		if (!list) continue;
		for (sz i = list.len(); i > 0; i--)
		{
			if (list.get(i - 1).source == s) list.remove_at(i - 1);
		}
		// Drop names no longer declared: names typed during edits would pile up (REQ-CORE-005).
		if (list.len()) continue;
		list.free();
		symbols.remove(d.name);
	}
}

<*
 Reads and indexes a file from disk (ADR-0004: its own Ast and arena).
*>
fn void? index_file(String path)
{
	char[] text = file::load(mem, path)!;
	defer free(text);
	Source* s = mem::new(Source, {
		.uri = path_to_uri(mem, path),
		.path = normalize_path(mem, path),
		.ast = syntax::parse((String)text),
	});
	sources.push(s);
	add_symbols(s);
}

<*
 Indexes an open document, overriding the disk version of the same file.
*>
fn Source* index_open(String uri, syntax::Ast* ast) @private
{
	Source* s = mem::new(Source, { .uri = uri.copy(mem), .path = uri_to_path(mem, uri), .ast = ast, .open = true });
	foreach (disk : sources)
	{
		if (disk.open || disk.path != s.path) continue;
		disk.hidden = true;
		remove_symbols(disk);
	}
	sources.push(s);
	add_symbols(s);
	return s;
}

<*
 Re-indexes an open document after its Ast was replaced.
*>
fn void reindex_open(Source* s, syntax::Ast* old_ast, syntax::Ast* ast) @private
{
	s.ast = old_ast;
	remove_symbols(s);
	s.ast = ast;
	add_symbols(s);
}

<*
 Drops an open document; the disk version of the file, if indexed, becomes visible again.
*>
fn void unindex_open(Source* s) @private
{
	remove_symbols(s);
	foreach (i, src : sources)
	{
		if (src == s)
		{
			sources.remove_at(i);
			break;
		}
	}
	foreach (disk : sources)
	{
		if (!disk.hidden || disk.path != s.path) continue;
		disk.hidden = false;
		add_symbols(disk);
	}
	free_source(s);
}

<*
 The indexed top-level declarations named `name`, including methods of any type.
*>
fn Symbol[] symbols_named(String name)
{
	List{Symbol}* list = symbols.get_ref(name) ?? null;
	return list ? list.array_view() : {};
}

fn sz source_count() => sources.len();

<*
 True when a file directly in `dir` was indexed from disk.
*>
fn bool has_disk_source_in(String dir)
{
	foreach (s : sources)
	{
		if (s.open || s.path.len <= dir.len + 1 || !s.path.starts_with(dir) || s.path[dir.len] != '/') continue;
		if (!s.path[dir.len + 1..].contains("/")) return true;
	}
	return false;
}

<*
 The indexed top-level declarations (including methods) whose name contains `query`, ignoring
 ASCII case; at most MAX_CANDIDATES (workspace/symbol has no way to say more matched).
 Temp allocations: call inside @pool.
*>
fn List{Symbol} symbols_matching(String query)
{
	List{Symbol} out;
	out.tinit();
	String needle = query.to_lower_copy(tmem);
	symbols.@each(; String name, List{Symbol} list)
	{
		// The body is inlined: `return` here would leave symbols_matching.
		if (name.to_lower_copy(tmem).contains(needle))
		{
			foreach (s : list) if (out.len() < MAX_CANDIDATES) out.push(s);
		}
	};
	return out;
}
