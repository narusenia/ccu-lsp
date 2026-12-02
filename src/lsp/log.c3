module ccu::lsp;
import std::io, std::os::env, std::collections::object;

enum LogLevel
{
	ERROR,
	WARN,
	INFO,
	DEBUG,
}

const String[] LEVEL_NAMES = { "error", "warn", "info", "debug" };

LogLevel log_level = INFO;
bool log_level_from_env;
OutStream client;   // set once initialize arrives: notifications (logs, diagnostics) go here

fn LogLevel? parse_log_level(String name)
{
	foreach (i, n : LEVEL_NAMES)
	{
		if (n == name) return (LogLevel)i;
	}
	return NOT_FOUND~;
}

<*
 Applies CCU_LSP_LOG. Called once at startup, before any message is read.
*>
fn void log_init_from_env()
{
	@pool()
	{
		String? name = env::tget_var("CCU_LSP_LOG");
		if (catch name) return;
		if (try level = parse_log_level(name))
		{
			log_level = level;
			log_level_from_env = true;
			return;
		}
		log(WARN, "unknown CCU_LSP_LOG value '%s'", name);
	};
}

<*
 Applies the logLevel configuration key; CCU_LSP_LOG takes precedence.
*>
fn void log_set_level(LogLevel level)
{
	if (!log_level_from_env) log_level = level;
}

fn bool log_enabled(LogLevel level) => level <= log_level;

<*
 Writes one log line to stderr. stdout carries only LSP messages.
*>
fn void log(LogLevel level, String fmt, args...)
{
	if (!log_enabled(level)) return;
	@pool()
	{
		String text = string::tformat(fmt, ...args);
		io::eprintfn("[%s] %s", LEVEL_NAMES[level.ordinal], text);
		if (!client || level > WARN || worker_thread) return;
		Object* params = object::new_obj(tmem);
		params.set("type", level == ERROR ? 1 : 2);   // MessageType.Error / Warning
		params.set("message", text);
		if (catch err = notify(client, "window/logMessage", params))
		{
			io::eprintfn("[error] window/logMessage failed: %s", err);
		}
	};
}
