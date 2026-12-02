module ccu::lsp;
import std::io, std::encoding::json, std::collections::object;

excuse MISSING_CONTENT_LENGTH, BAD_CONTENT_LENGTH;

<*
 Reads one JSON-RPC message (base protocol: headers, blank line, body).

 @param [&inout] alloc : "Allocator for the returned body"
 @return? io::EOF, MISSING_CONTENT_LENGTH, BAD_CONTENT_LENGTH, io::UNEXPECTED_EOF
*>
fn String? read_message(Allocator alloc, InStream in)
{
	sz len = -1;
	@pool()
	{
		while (true)
		{
			String line = io::treadline(in)!;
			if (line.len == 0) break;
			if (line.starts_with("Content-Length:"))
			{
				long? n = line.strip_prefix("Content-Length:").trim().to_long();
				if (catch n) return BAD_CONTENT_LENGTH~;
				if (n < 0) return BAD_CONTENT_LENGTH~;
				len = (sz)n;
			}
			// Other headers (Content-Type) are ignored.
		}
	};
	if (len < 0) return MISSING_CONTENT_LENGTH~;
	char[] body = alloc::alloc_array(alloc, char, len);
	if (catch err = io::read_all(in, body))
	{
		alloc::free(alloc, body);
		return err~;
	}
	return (String)body;
}

<*
 Writes one JSON-RPC message with its Content-Length header. The caller flushes.
*>
fn void? write_message(OutStream out, String body)
{
	@pool()
	{
		io::write_all(out, string::tformat("Content-Length: %d\r\n\r\n", body.len))!;
	};
	io::write_all(out, body)!;
}

<*
 Serializes a JSON object and writes it as one message, flushing if the stream supports it.
*>
fn void? send(OutStream out, Object* msg)
{
	@pool()
	{
		write_message(out, json::marshal_try(tmem, msg)!)!;
	};
	if (&out.flush) out.flush()!;
}

<*
 Sends a notification. Temp allocations: call inside @pool.
*>
fn void? notify(OutStream out, String method, Object* params)
{
	Object* msg = object::new_obj(tmem);
	msg.set("jsonrpc", "2.0");
	msg.set("method", method);
	msg.set("params", params);
	send(out, msg)!;
}
