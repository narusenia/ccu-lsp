module ccu::index;
import std::io;

fn int hex_value(char c) @private
{
	if (c >= '0' && c <= '9') return c - '0';
	if (c >= 'a' && c <= 'f') return c - 'a' + 10;
	if (c >= 'A' && c <= 'F') return c - 'A' + 10;
	return -1;
}

<*
 The file path of a `file://` URI, percent-decoded. Other URIs are returned decoded as they are.
 shortcut: POSIX paths only; Windows drive letters (`file:///c%3A/...`) need handling when Windows is supported.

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
	return out.copy_str(alloc);
}

<*
 The `file://` URI of an absolute path, percent-encoding everything but unreserved characters and '/'.

 @param [&inout] alloc : "Allocator for the result"
*>
fn String path_to_uri(Allocator alloc, String path)
{
	DString out;
	out.init(mem, path.len + 16);
	defer out.free();
	out.append("file://");
	foreach (c : path)
	{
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
