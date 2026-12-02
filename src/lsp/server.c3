module csq::lsp;
import std::io, std::encoding::json, std::collections::object, std::time;

const int PARSE_ERROR = -32700;
const int INVALID_REQUEST = -32600;
const int METHOD_NOT_FOUND = -32601;
const int SERVER_NOT_INITIALIZED = -32002;

struct Server
{
	InStream in;
	OutStream out;
	Config config;
	bool initialized;
	bool shutdown;
}

<*
 Runs the message loop until `exit` or end of input.

 @return "Process exit code: 0 after shutdown then exit, 1 otherwise"
*>
fn int Server.run(&self)
{
	defer if (self.initialized) self.config.free(mem);
	while (true)
	{
		String? body = read_message(mem, self.in);
		if (catch err = body)
		{
			if (err == MISSING_CONTENT_LENGTH || err == BAD_CONTENT_LENGTH)
			{
				log(ERROR, "bad message header: %s", err);
				continue;
			}
			if (err != io::EOF) log(ERROR, "reading stdin failed: %s", err);
			return 1;
		}
		defer body.free(mem);
		bool exit;
		@pool()
		{
			exit = self.handle(body);
		};
		if (exit) return self.shutdown ? 0 : 1;
	}
}

<*
 Handles one message body. Temp allocations: call inside @pool.

 @return "True when the message was `exit`"
*>
fn bool Server.handle(&self, String body)
{
	Object* msg = json::tparse(body, JSON) ?? null;
	if (!msg || !msg.is_map())
	{
		log(ERROR, "malformed JSON-RPC message");
		self.reply_error(null, PARSE_ERROR, "Parse error");
		return false;
	}
	String? method = msg.get_string("method");
	Object* id = msg.get("id") ?? null;
	if (catch method)
	{
		// A response to a server request; the server sends none yet.
		return false;
	}
	Object* params = msg.get("params") ?? null;
	Clock start = clock::now();
	defer if (log_enabled(DEBUG)) log(DEBUG, "%s took %s", method, start.mark());

	if (method == "exit") return true;
	if (!id)
	{
		self.handle_notification(method, params);
		return false;
	}
	if (self.shutdown)
	{
		self.reply_error(id, INVALID_REQUEST, "Server is shutting down");
		return false;
	}
	if (!self.initialized && method != "initialize")
	{
		self.reply_error(id, SERVER_NOT_INITIALIZED, "Server not initialized");
		return false;
	}
	switch (method)
	{
		case "initialize":
			if (self.initialized)
			{
				self.reply_error(id, INVALID_REQUEST, "Server already initialized");
				return false;
			}
			self.reply(id, self.initialize(params));
		case "shutdown":
			self.shutdown = true;
			self.reply(id, null);
		default:
			self.reply_error(id, METHOD_NOT_FOUND, string::tformat("Unhandled method %s", method));
	}
	return false;
}

fn void Server.handle_notification(&self, String method, Object* params)
{
	// Before initialize, notifications other than exit are dropped (LSP spec).
	if (!self.initialized) return;
	switch (method)
	{
		case "initialized":
			break;
		default:
			log(DEBUG, "ignored notification %s", method);
	}
}

fn Object* Server.initialize(&self, Object* params)
{
	log_client = self.out;
	Object* opts = params ? params.get("initializationOptions") ?? null : null;
	self.config = parse_config(mem, opts);
	log_set_level(self.config.log_level);
	self.initialized = true;

	Object* result = object::new_obj(tmem);
	result.set("capabilities", object::new_obj(tmem));
	Object* info = result.set("serverInfo", object::new_obj(tmem));
	info.set("name", "csq-lsp");
	info.set("version", "0.1.0");
	return result;
}

fn void Server.reply(&self, Object* id, Object* result)
{
	Object* msg = object::new_obj(tmem);
	msg.set("jsonrpc", "2.0");
	msg.set("id", id);
	msg.set("result", result ?: object::new_null());
	self.write(msg);
}

fn void Server.reply_error(&self, Object* id, int code, String message)
{
	Object* msg = object::new_obj(tmem);
	msg.set("jsonrpc", "2.0");
	msg.set("id", id ?: object::new_null());
	Object* err = msg.set("error", object::new_obj(tmem));
	err.set("code", code);
	err.set("message", message);
	self.write(msg);
}

fn void Server.write(&self, Object* msg)
{
	if (catch err = send(self.out, msg)) io::eprintfn("[error] writing stdout failed: %s", err);
}
