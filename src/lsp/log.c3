module csq::lsp;
import std::io, std::os::env;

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

fn LogLevel? parse_log_level(String name)
{
	foreach (i, n : LEVEL_NAMES)
	{
		if (n == name) return (LogLevel)i;
	}
	return NOT_FOUND~;
}

<*
 Applies CSQ_LSP_LOG. Called once at startup, before any message is read.
*>
fn void log_init_from_env()
{
	@pool()
	{
		String? name = env::tget_var("CSQ_LSP_LOG");
		if (catch name) return;
		if (try level = parse_log_level(name))
		{
			log_level = level;
			log_level_from_env = true;
			return;
		}
		log(WARN, "unknown CSQ_LSP_LOG value '%s'", name);
	};
}

<*
 Applies the logLevel configuration key; CSQ_LSP_LOG takes precedence.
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
		io::eprintfn("[%s] %s", LEVEL_NAMES[level.ordinal], string::tformat(fmt, ...args));
	};
}
