module ccu::index;
import std::io;

fn int hex_value(char c) @private
{
	if (c >= '0' && c <= '9') return c - '0';
	if (c >= 'a' && c <= 'f') return c - 'a' + 10;
	if (c >= 'A' && c <= 'F') return c - 'A' + 10;
	return -1;
}

fn bool is_drive(String s) @inline @private
	=> s.len >= 2 && s[1] == ':' && ((s[0] >= 'a' && s[0] <= 'z') || (s[0] >= 'A' && s[0] <= 'Z'));

<*
 True for `/x`, `C:/x`, `C:\x` and `\x` (including `\\server\share`).
*>
fn bool is_absolute_path(String path)
{
	if (path.starts_with("/") || path.starts_with("\\")) return true;
	return is_drive(path) && path.len >= 3 && (path[2] == '/' || path[2] == '\\');
}

<*
 `path` with `/` separators and an uppercase drive letter, so that paths from the client,
 the file system and c3c compare equal on Windows. Unchanged on POSIX systems.

 @param [&inout] alloc : "Allocator for the result"
*>
fn String normalize_path(Allocator alloc, String path)
{
	String out = path.copy(alloc);
	$if env::WIN32:
		foreach (&c : out) if (*c == '\\') *c = '/';
		if (is_drive(out) && out[0] >= 'a') out[0] -= 'a' - 'A';
	$endif
	return out;
}

<*
 The file path of a `file://` URI, percent-decoded and normalized (`file:///c%3A/x` is `C:/x`).
 Other URIs are returned decoded as they are.

 @param [&inout] alloc : "Allocator for the result"
*>
fn String uri_to_path(Allocator alloc, String uri)
{
	String rest = uri;
	if (rest.starts_with("file://"))
	{
		rest = rest[7..];
		if (rest.starts_with("localhost/")) rest = rest[9..];
	}
	DString out;
	out.init(mem, rest.len);
	defer out.free();
	for (sz i = 0; i < rest.len; i++)
	{
		if (rest[i] == '%' && i + 2 < rest.len && hex_value(rest[i + 1]) >= 0 && hex_value(rest[i + 2]) >= 0)
		{
			out.append_char((char)(hex_value(rest[i + 1]) * 16 + hex_value(rest[i + 2])));
			i += 2;
			continue;
		}
		out.append_char(rest[i]);
	}
	String decoded = out.str_view();
	if (decoded.starts_with("/") && is_drive(decoded[1..])) decoded = decoded[1..];
	return normalize_path(alloc, decoded);
}

<*
 The `file://` URI of an absolute path, percent-encoding everything but unreserved characters,
 '/' and a drive letter's ':' (`C:\\x` is `file:///C:/x`, as Neovim writes it).

 @param [&inout] alloc : "Allocator for the result"
*>
fn String path_to_uri(Allocator alloc, String path)
{
	DString out;
	out.init(mem, path.len + 16);
	defer out.free();
	String p = normalize_path(mem, path);
	defer p.free(mem);
	out.append(is_drive(p) ? "file:///" : "file://");
	foreach (i, c : p)
	{
		if (i == 1 && is_drive(p))
		{
			out.append_char(':');
			continue;
		}
		switch
		{
			case c >= 'a' && c <= 'z':
			case c >= 'A' && c <= 'Z':
			case c >= '0' && c <= '9':
			case c == '-' || c == '.' || c == '_' || c == '~' || c == '/':
				out.append_char(c);
			default:
				out.appendf("%%%02X", c);
		}
	}
	return out.copy_str(alloc);
}
