module ccu;
import std::io, std::os::win32, std::time, std::collections::list, std::collections::object, ccu::lsp, ccu::index, ccu::features, ccu::project;

fn int main(String[] args)
{
	$if env::WIN32:
		// Binary stdio: text mode would turn the "\r\n" of message headers into "\r\r\n".
		win32::_setmode(0, 0x8000);   // _O_BINARY
		win32::_setmode(1, 0x8000);
	$endif
	lsp::log_init_from_env();
	index::init_documents();
	defer index::free_documents();
	lsp::Server server = { .in = io::stdin(), .out = io::stdout(), .on_initialize = &index_workspace, .on_exit = &features::stop_c3c };
	server.notifications.init(mem);
	server.notifications.set("textDocument/didOpen", &features::did_open);
	server.notifications.set("textDocument/didChange", &features::did_change);
	server.notifications.set("textDocument/didClose", &features::did_close);
	server.notifications.set("textDocument/didSave", &features::did_save);
	server.requests.init(mem);
	server.requests.set("textDocument/documentSymbol", &features::document_symbol);
	server.requests.set("textDocument/definition", &features::definition);
	server.requests.set("textDocument/hover", &features::hover);
	server.requests.set("textDocument/completion", &features::completion);
	server.requests.set("textDocument/signatureHelp", &features::signature_help);
	server.requests.set("textDocument/references", &features::references);
	server.requests.set("workspace/symbol", &features::workspace_symbol);
	server.requests.set("textDocument/prepareRename", &features::prepare_rename);
	server.requests.set("textDocument/rename", &features::rename);
	server.requests.set("textDocument/foldingRange", &features::folding_range);
	server.requests.set("textDocument/inlayHint", &features::inlay_hint);
	server.requests.set("textDocument/semanticTokens/full", &features::semantic_tokens_full);
	server.requests.set("textDocument/semanticTokens/range", &features::semantic_tokens_range);
	return server.run();
}

<*
 Indexes the standard library and the workspace sources (REQ-PROJ-001, REQ-PROJ-002).
 shortcut: synchronous, before the initialize reply; moves to the index thread with ADR-0003.
*>
fn void index_workspace(Object* params, lsp::Config* config)
{
	String root = workspace_root(params);
	features::configure_c3c(root, config.c3c_path, config.diagnostics_on_save);
	Clock clock = clock::now();
	String stdlib = project::find_stdlib(tmem, config.c3c_path, config.stdlib_path);
	if (stdlib.len)
	{
		List{String} files;
		files.tinit();
		project::add_dir(tmem, stdlib, true, &files);
		index_files(files.array_view());
		lsp::log(INFO, "indexed %d standard library files from %s in %d ms", files.len(), stdlib, clock.mark().to_ms());
	}
	if (!root.len) return;
	List{String} files = project::find_sources(tmem, root);
	index_files(files.array_view());
	lsp::log(INFO, "indexed %d workspace files under %s in %d ms", files.len(), root, clock.mark().to_ms());
	List{String} libs = project::find_library_sources(tmem, root);
	if (!libs.len()) return;
	index_files(libs.array_view());
	lsp::log(INFO, "indexed %d library files in %d ms", libs.len(), clock.mark().to_ms());
}

fn void index_files(String[] files)
{
	foreach (f : files)
	{
		if (catch err = index::index_file(f)) lsp::log(WARN, "cannot read %s: %s", f, err);
	}
}

<*
 The workspace root path: the first workspace folder, else `rootUri`, else `rootPath`; "" if none.
*>
fn String workspace_root(Object* params)
{
	if (!params) return "";
	Object* folders = params.get("workspaceFolders") ?? null;
	if (folders && folders.is_array() && folders.get_len())
	{
		if (try uri = folders.get_at(0).get_string("uri")) return index::uri_to_path(tmem, uri);
	}
	if (try uri = params.get_string("rootUri")) return index::uri_to_path(tmem, uri);
	return params.get_string("rootPath") ?? "";
}
