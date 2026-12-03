module ccu::lsp;
import std::io, std::encoding::json, std::collections::object, std::collections::map, std::collections::list, std::time;
import std::thread, std::thread::channel;

const int PARSE_ERROR = -32700;
const int INVALID_REQUEST = -32600;
const int METHOD_NOT_FOUND = -32601;
const int SERVER_NOT_INITIALIZED = -32002;
const int REQUEST_CANCELLED = -32800;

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
	ExitFn on_exit;                            // set by main, may be null
}

// The semantic token legend; the order matches index::SemanticKind and its modifier bits.
const String[] SEMANTIC_TOKEN_TYPES = { "namespace", "type", "struct", "enum", "interface", "parameter", "variable", "property", "enumMember", "function", "method", "macro", "decorator", "keyword", "string", "number" };
const String[] SEMANTIC_TOKEN_MODIFIERS = { "declaration", "readonly" };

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
		case "textDocument/signatureHelp": return "signatureHelpProvider";
		case "textDocument/references": return "referencesProvider";
		case "workspace/symbol": return "workspaceSymbolProvider";
		case "textDocument/rename": return "renameProvider";
		case "textDocument/foldingRange": return "foldingRangeProvider";
		case "textDocument/inlayHint": return "inlayHintProvider";
		case "textDocument/semanticTokens/full": return "semanticTokensProvider";
		default: return "";
	}
}

<*
 Work posted to the main thread by another thread (ADR-0003). Runs inside @pool on the
 main thread and owns `data`; `run` is false when the server stops first: then only free it.
*>
alias TaskFn = fn void(void* data, bool run);

<*
 Runs on the main thread after the message loop ends, before the inbox is destroyed:
 stops the threads that post to it.
*>
alias ExitFn = fn void();

struct Inbound @private
{
	String body;   // a message from the reader thread; owned by the inbox allocator
	TaskFn task;   // or work posted with `post`
	void* data;
}

struct Pending @private
{
	Object* msg;   // null when the body is not a JSON object
	bool cancelled;
	TaskFn task;
	void* data;
}

UnboundedChannel{Inbound}* inbox @private;   // reader and diagnostics threads -> main thread
Allocator inbox_alloc @private;
tlocal bool worker_thread;   // set by threads other than the main thread: log only to stderr

<*
 Hands `task` to the main thread; callable from any thread. When the server has stopped,
 the task runs at once with `run` false to free `data`.
*>
fn void post(TaskFn task, void* data)
{
	if (!inbox || @catch(inbox.push({ .task = task, .data = data }))) task(data, false);
}

<*
 Runs the message loop until `exit` or end of input. A reader thread reads stdin into the
 inbox; this thread handles the messages in order (ADR-0003).

 @return "Process exit code: 0 after shutdown then exit, 1 otherwise"
*>
fn int Server.run(&self)
{
	defer if (self.initialized) self.config.free(mem);
	defer self.notifications.free();
	defer self.requests.free();
	inbox_alloc = mem;
	inbox = channel::create_unbounded{Inbound}(inbox_alloc)!!;
	Thread reader;
	reader.create(&read_loop, self)!!;
	List{Pending} queue;
	queue.init(mem);
	int code = self.loop(&queue);
	// The reader stops after `exit` or at end of input, so the loop has ended only after it.
	(void)reader.join();
	if (self.on_exit) self.on_exit();
	foreach (p : queue) p.drop();
	queue.free();
	inbox.close();
	while (try ev = inbox.try_pop()) drop(ev);
	inbox.destroy();
	inbox = null;
	return code;
}

fn int Server.loop(&self, List{Pending}* queue)
{
	while (true)
	{
		if (!queue.len())
		{
			Inbound? ev = inbox.pop();
			if (catch ev) return 1;   // input ended without `exit`
			enqueue(queue, ev);
		}
		// Take everything already read, so `$/cancelRequest` reaches requests still waiting.
		while (try ev = inbox.try_pop()) enqueue(queue, ev);
		Pending? p = queue.pop_first();
		if (catch p) continue;   // only cancellations arrived
		bool exit;
		@pool()
		{
			exit = self.dispatch(&p);
		};
		p.drop();
		if (exit) return self.shutdown ? 0 : 1;
	}
}

fn int read_loop(void* arg) @private
{
	worker_thread = true;
	Server* self = arg;
	defer inbox.close();
	@pool_init(inbox_alloc, 64 * 1024)
	{
		while (true)
		{
			String? body = read_message(inbox_alloc, self.in);
			if (catch err = body)
			{
				if (err == MISSING_CONTENT_LENGTH || err == BAD_CONTENT_LENGTH)
				{
					log(ERROR, "bad message header: %s", err);
					continue;
				}
				if (err != io::EOF) log(ERROR, "reading stdin failed: %s", err);
				return 0;
			}
			bool exit = is_exit(body);
			if (catch inbox.push({ .body = body }))
			{
				body.free(inbox_alloc);
				return 0;
			}
			if (exit) return 0;   // stop reading: stdin may stay open after `exit`
		}
	};
}

fn bool is_exit(String body) @private
{
	if (!body.contains(`"exit"`)) return false;
	@pool()
	{
		Object* msg = json::tparse(body, JSON) ?? null;
		return msg && msg.is_map() && (msg.get_string("method") ?? "") == "exit";
	};
}

<*
 Parses a message into the queue; `$/cancelRequest` marks the waiting request instead (REQ-CORE-004).
*>
fn void enqueue(List{Pending}* queue, Inbound ev) @private
{
	if (ev.task)
	{
		queue.push({ .task = ev.task, .data = ev.data });
		return;
	}
	Object* msg = json::parse(inbox_alloc, ev.body, JSON) ?? null;
	ev.body.free(inbox_alloc);
	if (msg && !msg.is_map())
	{
		msg.free();
		msg = null;
	}
	if (!msg || (msg.get_string("method") ?? "") != "$/cancelRequest")
	{
		queue.push({ .msg = msg });
		return;
	}
	defer msg.free();
	Object* params = msg.get("params") ?? null;
	Object* id = params ? params.get("id") ?? null : null;
	if (!id) return;
	foreach (&p : queue)
	{
		Object* pid = p.msg ? p.msg.get("id") ?? null : null;
		if (pid && p.msg.has_key("method") && same_id(pid, id)) p.cancelled = true;
	}
}

fn bool same_id(Object* a, Object* b) @private
{
	if (a.is_int() && b.is_int()) return a.i == b.i;
	if (a.is_string() && b.is_string()) return a.s == b.s;
	return false;
}

fn void Pending.drop(&self)
{
	if (self.msg) self.msg.free();
	if (self.task) @pool() { self.task(self.data, false); };
}

fn void drop(Inbound ev) @private
{
	if (ev.task)
	{
		@pool() { ev.task(ev.data, false); };
		return;
	}
	ev.body.free(inbox_alloc);
}

<*
 Handles one queued message or task. Temp allocations: call inside @pool.

 @return "True when the message was `exit`"
*>
fn bool Server.dispatch(&self, Pending* p)
{
	if (p.task)
	{
		p.task(p.data, true);
		p.task = null;
		return false;
	}
	if (p.cancelled)
	{
		self.reply_error(p.msg.get("id")!!, REQUEST_CANCELLED, "Request cancelled");
		return false;
	}
	return self.handle(p.msg);
}

<*
 Handles one message; `msg` null means a body that is not a JSON object. Temp allocations: call inside @pool.

 @return "True when the message was `exit`"
*>
fn bool Server.handle(&self, Object* msg)
{
	if (!msg)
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
	if (self.notifications.has_key("textDocument/didSave")) sync.set("save", object::new_obj(tmem));   // SaveOptions without text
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
		else if (cap == "renameProvider")
		{
			caps.set(cap, object::new_obj(tmem)).set("prepareProvider", self.requests.has_key("textDocument/prepareRename"));
		}
		else if (cap == "signatureHelpProvider")
		{
			Object* help = caps.set(cap, object::new_obj(tmem));
			Object* triggers = help.set("triggerCharacters", object::new_array(tmem));
			triggers.push("(");
			triggers.push(",");
		}
		else if (cap == "semanticTokensProvider")
		{
			Object* tokens = caps.set(cap, object::new_obj(tmem));
			Object* legend = tokens.set("legend", object::new_obj(tmem));
			Object* types = legend.set("tokenTypes", object::new_array(tmem));
			foreach (t : SEMANTIC_TOKEN_TYPES) types.push(t);
			Object* mods = legend.set("tokenModifiers", object::new_array(tmem));
			foreach (m : SEMANTIC_TOKEN_MODIFIERS) mods.push(m);
			tokens.set("full", true);
			tokens.set("range", self.requests.has_key("textDocument/semanticTokens/range"));
		}
		else if (cap.len)
		{
			caps.set(cap, true);
		}
	};
	Object* info = result.set("serverInfo", object::new_obj(tmem));
	info.set("name", "ccu-lsp");
	info.set("version", "0.2.0");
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
