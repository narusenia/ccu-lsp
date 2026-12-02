# ADR-0003: Three-thread concurrency model

- Status: Accepted
- Date: 2026-12-02

## Context

The server must handle `$/cancelRequest` and `c3c` completion while processing requests. Windows has no `poll()` on pipes.

## Decision

- Reader thread: reads LSP messages from stdin and pushes them to a channel
- Main thread: processes messages in order; the only owner of documents and the index
- Diagnostics thread: runs and waits for `c3c`, pushes results to the channel, accepts kill requests
- Rejected: single thread with `poll()` (not portable); a worker pool for parallel parsing (premature; revisit if initial indexing is slow)

## Consequences

- No locks around shared state
