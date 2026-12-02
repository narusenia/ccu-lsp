# ADR-0004: One arena per document

- Status: Accepted
- Date: 2026-12-02

## Context

The server is long-running. Freeing AST nodes one by one leaks easily.

## Decision

- Each document owns a `DynamicArenaAllocator` for its tokens, AST and symbols; a re-parse builds a new arena and frees the old one
- The global symbol table maps document IDs to symbol arrays stored in document arenas
- Per-request data uses the temp allocator (`@pool`)
- Tests use a tracking allocator to detect leaks

## Consequences

- Pointers into a document's AST must not outlive its arena
