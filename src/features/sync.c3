module ccu::features;
import std::collections::object, std::collections::list, ccu::lsp, ccu::index, ccu::project;

fn void did_open(Object* params)
{
	Object* td = params ? params.get("textDocument") ?? null : null;
	if (!td) return lsp::log(WARN, "didOpen without textDocument");
	String? uri = td.get_string("uri");
	String? text = td.get_string("text");
	if (catch uri, text) return lsp::log(WARN, "didOpen without uri or text");
	index_dir_of(uri);
	index::open_document(uri, td.get_long("version") ?? 0, text);
	publish_syntax_errors(uri, index::get_document(uri)!!);
	request_c3c(uri);
}

<*
 Without a workspace root (REQ-PROJ-001: a single file), indexes the `.c3`/`.c3i` files next to
 `uri`, not below it: the file may sit in a large directory such as home. Before the document is
 opened, so its disk version is hidden by it.
*>
fn void index_dir_of(String uri) @private
{
	if (c3c_root.len) return;   // the workspace was indexed at initialize
	@pool()
	{
		String path = index::uri_to_path(tmem, uri);
		sz? slash = path.rindex_of_char('/');
		if (catch slash) return;
		String dir = path[:slash];
		if (index::has_disk_source_in(dir)) return;
		List{String} files;
		files.tinit();
		project::add_dir(tmem, dir, false, &files);
		foreach (f : files)
		{
			if (catch err = index::index_file(f)) lsp::log(WARN, "cannot read %s: %s", f, err);
		}
		lsp::log(INFO, "no workspace root: indexed %d files in %s", files.len(), dir);
	};
}

fn void did_save(Object* params)
{
	Object* td = params ? params.get("textDocument") ?? null : null;
	String? uri = td ? td.get_string("uri") : NOT_FOUND~;
	if (catch uri) return lsp::log(WARN, "didSave without textDocument.uri");
	request_c3c(uri);
}

fn void did_change(Object* params)
{
	Object* td = params ? params.get("textDocument") ?? null : null;
	Object* changes = params ? params.get("contentChanges") ?? null : null;
	String? uri = td ? td.get_string("uri") : NOT_FOUND~;
	if (catch uri) return lsp::log(WARN, "didChange without textDocument.uri");
	index::Document*? doc = index::get_document(uri);
	if (catch doc) return lsp::log(WARN, "didChange for unopened %s", uri);
	if (!changes || !changes.is_array()) return lsp::log(WARN, "didChange without contentChanges");
	doc.version = td.get_long("version") ?? doc.version;
	apply_changes(doc, changes);
	doc.reparse();
	publish_syntax_errors(uri, doc);
}

<*
 Applies the changes in order; stops at the first malformed one.
*>
fn void apply_changes(index::Document* doc, Object* changes) @private
{
	for (sz i = 0; i < changes.get_len(); i++)
	{
		Object* change = changes.get_at(i);
		String? text = change.get_string("text");
		if (catch text) return lsp::log(WARN, "didChange entry without text");
		Object* range = change.get("range") ?? null;
		if (!range)
		{
			doc.edit(0, doc.text.len, text);
			continue;
		}
		sz? start = range_offset(doc.text, range, "start");
		sz? end = range_offset(doc.text, range, "end");
		if (catch start, end) return lsp::log(WARN, "didChange entry with a malformed range");
		if (start > end) return lsp::log(WARN, "didChange range ends before it starts");
		doc.edit(start, end, text);
	}
}

fn void did_close(Object* params)
{
	Object* td = params ? params.get("textDocument") ?? null : null;
	String? uri = td ? td.get_string("uri") : NOT_FOUND~;
	if (catch uri) return lsp::log(WARN, "didClose without textDocument.uri");
	index::close_document(uri);
	publish_syntax_errors(uri, null);
}

fn sz? range_offset(String text, Object* range, String key) @private
{
	Object* pos = range.get(key)!;
	return lsp::position_to_offset(text, pos.get_long("line")!, pos.get_long("character")!);
}
