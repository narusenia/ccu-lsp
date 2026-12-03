# FEAT requirements (LSP features)

## REQ-FEAT-001: v0.1 feature set

| Item | Value |
|------|-------|
| ID | REQ-FEAT-001 |
| Priority | Must |
| Status | Draft |

### Description

- Diagnostics (REQ-PROJ-003, plus own syntax errors)
- `textDocument/documentSymbol`
- `textDocument/definition`
- `textDocument/hover`: signature and doc contract
- `textDocument/completion`: identifiers in scope, keywords, modules

### Acceptance criteria

- [x] Each feature works in Neovim on a sample project and on the standard library (`mise run check:nvim`)

### Dependencies

- REQ-CORE-001 to REQ-CORE-005, REQ-PROJ-001 to REQ-PROJ-003

## REQ-FEAT-002: v0.2 feature set

| Item | Value |
|------|-------|
| ID | REQ-FEAT-002 |
| Priority | Must |
| Status | Draft |

### Description

- Member completion (`foo.` → fields and methods) using REQ-CORE-006
- `textDocument/signatureHelp`
- `textDocument/references`
- `workspace/symbol`
- Own diagnostics for unresolved symbols (REQ-PROJ-005)

### Acceptance criteria

- [x] Each feature works in Neovim on a sample project and on the standard library (`mise run check:nvim`)

### Dependencies

- REQ-FEAT-001, REQ-CORE-006, REQ-PROJ-004

## REQ-FEAT-003: v0.3 feature set

| Item | Value |
|------|-------|
| ID | REQ-FEAT-003 |
| Priority | Should |
| Status | Draft |

### Description

- `textDocument/rename`
- `textDocument/semanticTokens`
- `textDocument/inlayHint` (types and parameter names)
- `textDocument/foldingRange`

Later (unscheduled): formatting, code actions, call hierarchy, showing macro expansion.

### Acceptance criteria

- [x] Each feature works in Neovim on a sample project and on the standard library (`mise run check:nvim`)

### Dependencies

- REQ-FEAT-002
