module ccu::lsp;
import std::io, std::encoding::json, std::collections::object, std::collections::map, std::time;

const int PARSE_ERROR = -32700;
const int INVALID_REQUEST = -32600;
const int METHOD_NOT_FOUND = -32601;
const int SERVER_NOT_INITIALIZED = -32002;

<*
 Handles a notification. Runs inside @pool; params may be null.
*>
alias NotifyFn = fn void(Object* params);

<*
 Handles a request. Runs inside @pool; params may be null. A null result is sent as `null`.
*>
alias RequestFn = fn Object*(Object* params);

<*
 Runs once the configuration of `initialize` is parsed, before the reply: workspace indexing.
 Runs inside @pool; params may be null.
*>
alias InitFn = fn void(Object* params, Config* config);

struct Server
{
	InStream in;
	OutStream out;
	Config config;
	bool initialized;
	bool shutdown;
	HashMap{String, NotifyFn} notifications;   // registered by main; lsp depends on no other module
	HashMap{String, RequestFn} requests;       // registered by main; each adds its capability (see `capability_of`)
	InitFn on_initialize;                      // set by main, may be null
}

<*
 The server capability that announces a request method, or "" if none is needed.
*>
fn String capability_of(String method) @private
{
	switch (method)
	{
		case "textDocument/documentSymbol": return "documentSymbolProvider";
		case "textDocument/definition": return "definitionProvider";
		case "textDocument/hover": return "hoverProvider";
		case "textDocument/completion": return "completionProvider";
		default: return "";
	}
}

<*
 Runs the message loop until `exit` or end of input.

 @return "Process exit code: 0 after shutdown then exit, 1 otherwise"
*>
fn int Server.run(&self)
{
	defer if (self.initialized) self.config.free(mem);
	defer self.notifications.free();
	defer self.requests.free();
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
			if (try handler = self.requests.get(method))
			{
				self.reply(id, handler(params));
				return false;
			}
			self.reply_error(id, METHOD_NOT_FOUND, string::tformat("Unhandled method %s", method));
	}
	return false;
}

fn void Server.handle_notification(&self, String method, Object* params)
{
	// Before initialize, notifications other than exit are dropped (LSP spec).
	if (!self.initialized) return;
	if (try handler = self.notifications.get(method))
	{
		handler(params);
		return;
	}
	if (method != "initialized") log(DEBUG, "ignored notification %s", method);
}

fn Object* Server.initialize(&self, Object* params)
{
	client = self.out;
	Object* opts = params ? params.get("initializationOptions") ?? null : null;
	self.config = parse_config(mem, opts);
	log_set_level(self.config.log_level);
	self.initialized = true;
	if (self.on_initialize) self.on_initialize(params, &self.config);

	position_utf16 = !client_offers_utf8(params);
	Object* result = object::new_obj(tmem);
	Object* caps = result.set("capabilities", object::new_obj(tmem));
	caps.set("positionEncoding", position_utf16 ? "utf-16" : "utf-8");
	Object* sync = caps.set("textDocumentSync", object::new_obj(tmem));
	sync.set("openClose", true);
	sync.set("change", 2);   // TextDocumentSyncKind.Incremental (REQ-CORE-002)
	self.requests.@each(; String method, RequestFn handler)
	{
		String cap = capability_of(method);
		if (cap == "completionProvider")
		{
			// Options instead of `true`: `.` and `::` start member and path completion.
			Object* completion = caps.set(cap, object::new_obj(tmem));
			Object* triggers = completion.set("triggerCharacters", object::new_array(tmem));
			triggers.push(".");
			triggers.push(":");
		}
		else if (cap.len)
		{
			caps.set(cap, true);
		}
	};
	Object* info = result.set("serverInfo", object::new_obj(tmem));
	info.set("name", "ccu-lsp");
	info.set("version", "0.1.0");
	return result;
}

fn bool client_offers_utf8(Object* params) @private
{
	if (!params) return false;
	Object* caps = params.get("capabilities") ?? null;
	Object* general = caps ? caps.get("general") ?? null : null;
	Object* encodings = general ? general.get("positionEncodings") ?? null : null;
	if (!encodings || !encodings.is_array()) return false;
	for (sz i = 0; i < encodings.get_len(); i++)
	{
		if (try e = encodings.get_string_at(i) && e == "utf-8") return true;
	}
	return false;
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
