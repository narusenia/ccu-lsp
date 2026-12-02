# ADR-0001: Own error-tolerant parser, c3c for diagnostics

- Status: Accepted
- Date: 2026-12-02

## Context

Completion, go to definition and hover must work on code that is being edited and is usually broken. `c3c -P` prints the AST as JSON, but only for code that parses. Linking the c3c frontend (C) would not be "written in C3" and depends on internal APIs. Reimplementing full type checking is too costly to keep in step with the language.

## Decision

- Write an error-tolerant recursive descent parser and symbol index in C3
- Leave exact diagnostics (type errors, etc.) to `c3c` (ADR-0002)

## Consequences

- The parser must follow c3c syntax changes; the standard library parse test catches regressions
- Type inference is partial by design (REQ-CORE-006)
