module ccu::features;
import std::collections::object, ccu::lsp, ccu::index;

<*
 textDocument/semanticTokens/full: names, keywords and literals, encoded as relative
 (deltaLine, deltaStart, length, type, modifiers) groups.
*>
fn Object* semantic_tokens_full(Object* params) => semantic_tokens(params, false);

<*
 textDocument/semanticTokens/range: the tokens starting inside the requested range.
*>
fn Object* semantic_tokens_range(Object* params) => semantic_tokens(params, true);

fn Object* semantic_tokens(Object* params, bool ranged) @private
{
	Object* td = params ? params.get("textDocument") ?? null : null;
	String? uri = td ? td.get_string("uri") : NOT_FOUND~;
	if (catch uri) return null;
	index::Document*? doc = index::get_document(uri);
	if (catch doc) return null;
	sz first = 0;
	sz last = sz::max;
	if (ranged)
	{
		Object*? r = params.get("range");
		if (catch r) return null;
		first = offset_of(doc.text, r.get("start") ?? null);
		last = offset_of(doc.text, r.get("end") ?? null, doc.text.len);
	}
	String text = doc.text;
	Object* data = object::new_array(tmem);
	long line;
	long character;      // of the previous token, in position units
	sz pos;              // the byte offset `line`/`character` stand for
	sz line_start;
	foreach (t : index::semantic_tokens(doc.source.uri, doc.ast, first, last))
	{
		long prev_line = line;
		for (; pos < t.start; pos++)
		{
			if (text[pos] != '\n') continue;
			line++;
			line_start = pos + 1;
		}
		long start = units(text[line_start:t.start - line_start]);
		data.push(line - prev_line);
		data.push(line == prev_line ? start - character : start);
		data.push(units(text[t.start:t.len]));
		data.push((long)t.kind.ordinal);
		data.push((long)t.modifiers);
		character = start;
	}
	Object* result = object::new_obj(tmem);
	result.set("data", data);
	return result;
}

<*
 The length of `s` in position units: UTF-16 code units or bytes (REQ-CORE-003).
*>
fn long units(String s) @private
{
	if (!lsp::position_utf16) return s.len;
	long n;
	foreach (c : s)
	{
		if (c >= 0x80 && c < 0xC0) continue;   // UTF-8 continuation byte
		n += c >= 0xF0 ? 2 : 1;
	}
	return n;
}
