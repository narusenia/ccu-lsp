module ccu::features;
import std::collections::object, std::collections::list, ccu::lsp, ccu::index, ccu::syntax;

<*
 The document and offset of a TextDocumentPositionParams.
*>
fn index::Document*? document_at(Object* params, sz* offset) @private
{
	if (!params) return NOT_FOUND~;
	String uri = params.get("textDocument")!.get_string("uri")!;
	Object* pos = params.get("position")!;
	index::Document* doc = index::get_document(uri)!;
	*offset = lsp::position_to_offset(doc.text, pos.get_long("line")!, pos.get_long("character")!);
	return doc;
}

<*
 textDocument/prepareRename: the range of the name at the position when it resolves, else null.
*>
fn Object* prepare_rename(Object* params)
{
	sz offset;
	index::Document*? doc = document_at(params, &offset);
	if (catch doc) return null;
	syntax::Span? span = index::rename_span(doc.source.uri, doc.ast, offset);
	if (catch span) return null;
	return range(doc.text, span.start, span.end());
}

<*
 True when renaming may edit the file at `uri`: an open document or a file under the workspace
 root, never the standard library or an extracted library.
*>
fn bool editable(String uri) @private
{
	if (@ok(index::get_document(uri))) return true;
	if (!c3c_root.len) return false;
	String path = index::uri_to_path(tmem, uri);
	return path.starts_with(c3c_root) && path[c3c_root.len..].starts_with("/");
}

<*
 textDocument/rename: a WorkspaceEdit replacing the declaration at the position and every
 reference to it with `newName`; null when the name does not resolve, the new name is not a name
 of the same kind, or an edit would fall outside the workspace.
*>
fn Object* rename(Object* params)
{
	sz offset;
	index::Document*? doc = document_at(params, &offset);
	if (catch doc) return null;
	String? new_name = params.get_string("newName");
	if (catch new_name) return null;
	List{index::Location}? found = index::rename_locations(doc.source.uri, doc.ast, offset, new_name);
	if (catch found) return null;
	Object* changes = object::new_obj(tmem);
	foreach (l : found)
	{
		if (!editable(l.uri))
		{
			lsp::log(INFO, "rename refused: %s is outside the workspace", l.uri);
			return null;
		}
		Object* edits = changes.get(l.uri) ?? changes.set(l.uri, object::new_array(tmem));
		Object* edit = object::new_obj(tmem);
		edit.set("range", range(l.ast.src, l.span.start, l.span.end()));
		edit.set("newText", new_name);
		edits.push_object(edit);
	}
	Object* result = object::new_obj(tmem);
	result.set("changes", changes);
	return result;
}
