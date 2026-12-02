module csq;
import std::io, csq::lsp;

fn int main(String[] args)
{
	lsp::log_init_from_env();
	lsp::Server server = { .in = io::stdin(), .out = io::stdout() };
	return server.run();
}
