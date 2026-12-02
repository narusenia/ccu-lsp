// Check-only (no main): reading stdin line by line until EOF.
import std::io;

fn void echo_stdin()
{
	while (true)
	{
		@pool()
		{
			String? line = io::treadline();     // defaults to io::stdin()
			if (catch err = line)
			{
				if (err != io::EOF) io::eprintfn("read failed: %s", err);
				return;
			}
			io::printfn("echo: %s", line);
		};
	}
}
