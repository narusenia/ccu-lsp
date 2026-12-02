module csq::features;
import std::collections::object, csq::lsp, csq::index;

<*
 Publishes the own parser's syntax errors for `doc` (REQ-CORE-002), or an
 empty list for a closed document (`doc` null). Errors from c3c come later (ADR-0002).
*>
fn void publish_syntax_errors(String uri, index::Document* doc)
{
	if (!lsp::client) return;
	@pool()
	{
		Object* list = object::new_array(tmem);
		if (doc)
		{
			foreach (e : doc.ast.errors)
			{
				Object* d = object::new_obj(tmem);
				d.set("range", range(doc.text, e.start, (sz)e.start + e.len));
				d.set("severity", 1);   // DiagnosticSeverity.Error
				d.set("source", "csq-lsp");
				d.set("message", e.message);
				list.push_object(d);
			}
		}
		Object* params = object::new_obj(tmem);
		params.set("uri", uri);
		if (doc) params.set("version", doc.version);
		params.set("diagnostics", list);
		if (catch err = lsp::notify(lsp::client, "textDocument/publishDiagnostics", params))
		{
			lsp::log(ERROR, "publishDiagnostics failed: %s", err);
		}
	};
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
