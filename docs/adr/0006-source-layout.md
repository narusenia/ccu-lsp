# ADR-0006: Source layout by layer

- Status: Accepted
- Date: 2026-12-02

## Context

The server has a protocol layer, a parser, a symbol index with per-document arenas (ADR-0004), project and `c3c` handling (ADR-0002, ADR-0003) and many LSP features. Without fixed boundaries the features would reach into protocol and parser internals.

## Decision

```
project.json
src/
  main.c3                  # startup, the three threads (ADR-0003)
  lsp/       csq::lsp      # JSON-RPC I/O, message types, dispatch, position encoding
  syntax/    csq::syntax   # lexer, error-tolerant parser, AST
  index/     csq::index    # symbol table, document arenas, type inference
  project/   csq::project  # source and stdlib discovery, c3c diagnostics thread
  features/  csq::features # completion, hover, definition, ...; one file per feature
test/
  unit/                    # @test functions, per module
  protocol/                # scripted exchanges and the C3 test runner
  fixtures/                # sample projects
```

- Dependencies point one way: `features → index → syntax`. `lsp` depends on no other server module; `main.c3` wires everything together
- JSON uses `std::encoding::json`; gaps get a thin layer inside `lsp`

## Consequences

- A feature is added as one file in `features/` plus its dispatch entry
- `syntax` and `index` can be unit-tested without the protocol
