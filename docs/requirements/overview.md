# Requirements: csq-lsp

## Overview

csq-lsp is a Language Server Protocol server for [C3](https://c3-lang.org), written in C3.

- **Rich**: offer more features than existing C3 language servers (notably accurate member completion, references, rename, semantic tokens and inlay hints)
- **Lightweight**: a single native binary with no dependencies beyond the C3 standard library and `c3c`
- **Dogfooding**: built in C3 to exercise the language and its standard library
- **AI ready**: the project also produces a C3 agent skill and rules (`.agents/`) so that coding agents write correct C3

Decisions and their reasons are recorded in `docs/adr/`.

## Scope

### In scope

- LSP features in three stages (`REQ-FEAT`, `docs/implementation/roadmap.md`)
- An error-tolerant C3 parser and symbol index written in C3 (`REQ-CORE`)
- Project and standard library resolution, compiler diagnostics through `c3c` (`REQ-PROJ`)
- A C3 agent skill, rules and evals (`REQ-AI`)
- C3 language version: c3c 0.8.x only
- Platforms: macOS and Linux (supported), Windows (builds; best effort)
- Reference editor for testing: Neovim

### Out of scope

- Older C3 syntax (before 0.8)
- Full type checking (left to `c3c`)
- Macro expansion and compile-time evaluation (`$typeof`, etc.) before v0.3
- Linking the `c3c` frontend as a library

## Requirements

| ID | Title | Priority | Status |
|----|-------|----------|--------|
| REQ-CORE-001 | Error-tolerant parser written in C3 | Must | Draft |
| REQ-CORE-002 | Document synchronization and re-parsing | Must | Draft |
| REQ-CORE-003 | Position encoding | Must | Draft |
| REQ-CORE-004 | Three-thread concurrency model | Must | Draft |
| REQ-CORE-005 | Arena-based memory management | Must | Draft |
| REQ-CORE-006 | Type inference for member completion | Must | Draft |
| REQ-PROJ-001 | Project source discovery | Must | Draft |
| REQ-PROJ-002 | Standard library discovery | Must | Draft |
| REQ-PROJ-003 | Compiler diagnostics through c3c | Must | Draft |
| REQ-PROJ-004 | `.c3l` dependency libraries | Should | Draft |
| REQ-PROJ-005 | Own diagnostics for unresolved symbols | Should | Draft |
| REQ-FEAT-001 | v0.1 feature set | Must | Draft |
| REQ-FEAT-002 | v0.2 feature set | Must | Draft |
| REQ-FEAT-003 | v0.3 feature set | Should | Draft |
| REQ-AI-001 | C3 agent skill | Must | Draft |
| REQ-AI-002 | C3 agent rules | Must | Draft |
| REQ-AI-003 | Skill evals | Must | Draft |

## Open questions

Not yet decided; to be settled before implementation starts.

- Server configuration (`initializationOptions` keys and defaults)
- Test strategy (unit tests, LSP protocol tests, Neovim end-to-end)
- Build and distribution (release binaries, Neovim / editor setup)
- Source layout of the server
- Logging (`window/logMessage`, log file, verbosity)
