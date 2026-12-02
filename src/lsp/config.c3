module ccu::lsp;
import std::collections::object;

<*
 Server configuration from initializationOptions (REQ-OPS-001).
 Strings are owned by the allocator given to parse_config.
*>
struct Config
{
	String c3c_path;
	String stdlib_path;          // empty: resolve from `c3c --version`
	bool diagnostics_on_save;
	LogLevel log_level;
}

<*
 Builds the configuration. Unknown keys and wrongly typed values are logged and ignored.

 @param [&inout] alloc : "Allocator for the strings in the result"
 @param opts : "initializationOptions, or null when absent"
*>
fn Config parse_config(Allocator alloc, Object* opts)
{
	Config c = { .diagnostics_on_save = true, .log_level = INFO };
	String c3c_path = "c3c";
	String stdlib_path = "";
	if (opts && !opts.is_null())
	{
		if (!opts.is_map())
		{
			log(WARN, "initializationOptions is not an object; using defaults");
		}
		else
		{
			opts.@each_entry(; String key, Object* v)
			{
				switch (key)
				{
					case "c3cPath":
						if (v.is_string()) { c3c_path = v.s; } else { warn_type(key, "a string"); }
					case "stdlibPath":
						if (v.is_string()) { stdlib_path = v.s; } else { warn_type(key, "a string"); }
					case "logLevel":
						if (!v.is_string())
						{
							warn_type(key, "a string");
						}
						else if (try level = parse_log_level(v.s))
						{
							c.log_level = level;
						}
						else
						{
							log(WARN, "unknown logLevel '%s'", v.s);
						}
					case "diagnostics":
						if (!v.is_map())
						{
							warn_type(key, "an object");
							break;
						}
						v.@each_entry(; String sub, Object* sv)
						{
							if (sub != "onSave")
							{
								log(WARN, "unknown configuration key 'diagnostics.%s'", sub);
							}
							else if (sv.is_bool())
							{
								c.diagnostics_on_save = sv.b;
							}
							else
							{
								warn_type("diagnostics.onSave", "a boolean");
							}
						};
					default:
						log(WARN, "unknown configuration key '%s'", key);
				}
			};
		}
	}
	c.c3c_path = c3c_path.copy(alloc);
	c.stdlib_path = stdlib_path.copy(alloc);
	return c;
}

fn void warn_type(String key, String expected) @private
{
	log(WARN, "configuration key '%s' must be %s; ignored", key, expected);
}

fn void Config.free(&self, Allocator alloc)
{
	self.c3c_path.free(alloc);
	self.stdlib_path.free(alloc);
}
