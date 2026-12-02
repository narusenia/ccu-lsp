module ccu::lsp;

<*
 True when the client did not offer utf-8, so `character` counts UTF-16 code units (REQ-CORE-003).
*>
bool position_utf16 = true;

<*
 Converts an LSP position to a byte offset in `text`. Out-of-range lines and
 characters clamp to the end of the text or the line, as the spec requires.
 shortcut: scans from the start of the text and treats only \n as a line break; add a line index when large files get slow.
*>
fn sz position_to_offset(String text, long line, long character)
{
	sz i = 0;
	for (long l = 0; l < line; l++)
	{
		sz? nl = text[i..].index_of_char('\n');
		if (catch nl) return text.len;
		i += nl + 1;
	}
	long units = 0;
	while (i < text.len && units < character)
	{
		char c = text[i];
		if (c == '\n' || c == '\r') break;
		sz width = c < 0x80 ? 1 : c < 0xE0 ? 2 : c < 0xF0 ? 3 : 4;
		units += position_utf16 && width == 4 ? 2 : position_utf16 ? 1 : width;
		i = i + width > text.len ? text.len : i + width;
	}
	return i;
}

struct Position
{
	long line;
	long character;
}

<*
 Converts a byte offset in `text` to an LSP position; the inverse of position_to_offset.
 shortcut: scans from the start of the text, like position_to_offset.

 @require offset <= text.len
*>
fn Position offset_to_position(String text, sz offset)
{
	Position pos;
	sz line_start = 0;
	for (sz i = 0; i < offset; i++)
	{
		if (text[i] != '\n') continue;
		pos.line++;
		line_start = i + 1;
	}
	for (sz i = line_start; i < offset; i++)
	{
		char c = text[i];
		if (c >= 0x80 && c < 0xC0) continue;   // UTF-8 continuation byte
		pos.character += position_utf16 && c >= 0xF0 ? 2 : 1;
	}
	if (!position_utf16) pos.character = offset - line_start;
	return pos;
}
