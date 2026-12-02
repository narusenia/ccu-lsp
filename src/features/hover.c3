module ccu::features;
import std::collections::object, std::collections::list, ccu::lsp, ccu::index, ccu::syntax;

<*
 textDocument/hover: the signature of the declaration under the cursor in a c3 code block,
 followed by its doc contract (description, @param, @require, @return); null if nothing resolves.
*>
fn Object* hover(Object* params)
{
	List{index::Resolved}? found = resolve_at(params);
	if (catch found) return null;
	if (!found.len()) return null;
	Object* contents = object::new_obj(tmem);
	contents.set("kind", "markdown");
	contents.set("value", hover_markdown(found[0].ast, found[0].decl));
	Object* result = object::new_obj(tmem);
	result.set("contents", contents);
	return result;
}

fn String hover_markdown(syntax::Ast* ast, syntax::Decl* d)
{
	DString md;
	md.tinit();
	md.appendf("```c3\n%s\n```", signature(ast, d));
	syntax::Doc* doc = d.doc;
	if (!doc) return md.str_view();
	String text = ast.text(doc.text).trim();
	if (text.len)
	{
		md.append("\n\n");
		foreach (i, line : text.tsplit("\n"))
		{
			if (i) md.append_char('\n');
			md.append(line.trim());
		}
	}
	bool first = true;
	foreach (p : doc.params) contract_line(&md, &first, "", ast.text(p.span));
	foreach (r : doc.requires) contract_line(&md, &first, "@require ", ast.text(r.span));
	if (doc.returns.len) contract_line(&md, &first, "@return ", ast.text(doc.returns));
	return md.str_view();
}

fn void contract_line(DString* md, bool* first, String prefix, String text) @private
{
	md.append(*first ? "\n\n" : "  \n");   // trailing spaces: a markdown line break
	*first = false;
	md.appendf("%s%s", prefix, text.trim());
}

<*
 The declaration's source from its start (after the doc contract) up to its body,
 its variable initializer or its member list, trimmed.
*>
fn String signature(syntax::Ast* ast, syntax::Decl* d)
{
	uint start = d.doc ? d.doc.span.end() : d.span.start;
	uint end = d.span.end();
	switch (d.kind)
	{
		case FUNC:
		case MACRO:
			if (d.body) end = d.body.span.start;
		case VAR:
			if (d.init) end = d.init.span.start;
		case STRUCT:
		case UNION:
		case BITSTRUCT:
		case ENUM:
		case CONSTSET:
		case INTERFACE:
			uint name_end = d.name_span.end();
			if (try brace = ast.src[name_end:end - name_end].index_of_char('{')) end = name_end + (uint)brace;
		default:
			break;
	}
	if (end < start) return "";
	String sig = ast.src[start:end - start].trim();
	if (sig.ends_with("=")) sig = sig[:sig.len - 1].trim();
	if (sig.ends_with(";")) sig = sig[:sig.len - 1].trim();
	return sig;
}
