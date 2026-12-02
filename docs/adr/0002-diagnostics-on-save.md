# ADR-0002: Compiler diagnostics on open and save

- Status: Accepted
- Date: 2026-12-02

## Context

`c3c compile -C --lsp` prints machine-readable `LSPERR|severity|"path"|line|col|"message"` lines. It reads files from disk only. When a file has syntax errors, type errors are not reported. Semantic analysis stops at the first error, so one run reports at most one type error.

## Decision

- Run `c3c -C --lsp` on `didOpen` and `didSave`; kill a running process on a new save
- On `didChange`, publish only the own parser's syntax errors
- Rejected: copying unsaved buffers into a temporary project on every change (too heavy)

## Consequences

- Type errors appear only after save, one at a time; accepted for v0.1. Unresolved identifiers and members are reported by the server itself from v0.2 (REQ-PROJ-005)
