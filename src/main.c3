module csq;
import std::io, csq::lsp, csq::index, csq::features;

fn int main(String[] args)
{
	lsp::log_init_from_env();
	index::init_documents();
	defer index::free_documents();
	lsp::Server server = { .in = io::stdin(), .out = io::stdout() };
	server.notifications.init(mem);
	server.notifications.set("textDocument/didOpen", &features::did_open);
	server.notifications.set("textDocument/didChange", &features::did_change);
	server.notifications.set("textDocument/didClose", &features::did_close);
	server.requests.init(mem);
	server.requests.set("textDocument/documentSymbol", &features::document_symbol);
	return server.run();
}
