# OPS requirements (configuration, logging, tests, build and distribution)

## REQ-OPS-001: Server configuration

| Item | Value |
|------|-------|
| ID | REQ-OPS-001 |
| Priority | Must |
| Status | Draft |

### Description

The server reads these `initializationOptions` keys:

| Key | Default | Purpose |
|---|---|---|
| `c3cPath` | `c3c` on `PATH` | The `c3c` executable |
| `stdlibPath` | `<Installed directory>/lib/std` from `c3c --version` | Standard library override (REQ-PROJ-002) |
| `diagnostics.onSave` | `true` | Run `c3c` diagnostics on open and save (REQ-PROJ-003) |
| `logLevel` | `"info"` | Log verbosity (REQ-OPS-002) |

Dotted keys are nested objects: `diagnostics.onSave` is written as `{"diagnostics": {"onSave": false}}`.

`workspace/didChangeConfiguration` is not supported: a configuration change takes effect when the server restarts. Unknown keys and values of the wrong type are ignored with a warning (REQ-OPS-002).

### Acceptance criteria

- [x] Every key works with its default when `initializationOptions` is absent
- [x] A set key overrides its default
- [x] An unknown key or a wrongly typed value logs a warning and does not stop initialization

### Dependencies

- REQ-PROJ-002, REQ-PROJ-003

## REQ-OPS-002: Logging

| Item | Value |
|------|-------|
| ID | REQ-OPS-002 |
| Priority | Must |
| Status | Draft |

### Description

- Logs go to stderr only; nothing but LSP messages is written to stdout. There is no log file: editors collect stderr (Neovim writes it to `lsp.log`).
- Levels: `error`, `warn`, `info` (default), `debug`. `debug` adds each message's method and processing time, and each `c3c` command line and exit code.
- The level comes from the `logLevel` key (REQ-OPS-001). The environment variable `CCU_LSP_LOG` takes precedence and also applies before `initialize`.
- `warn` and `error` entries are also sent as `window/logMessage` (for example an unknown configuration key, or `c3c` not found). `window/showMessage` is used only for fatal errors that stop the server from working.

### Acceptance criteria

- [x] Nothing other than LSP messages appears on stdout at any level
- [x] `CCU_LSP_LOG=debug` logs messages received before `initialize`
- [x] A missing `c3c` produces a `window/logMessage` warning

### Dependencies

- REQ-OPS-001

## REQ-OPS-003: Test strategy

| Item | Value |
|------|-------|
| ID | REQ-OPS-003 |
| Priority | Must |
| Status | Draft |

### Description

Three layers, all run by `mise run test` locally and in CI (GitHub Actions on macOS and Linux):

| Layer | Target | Method |
|---|---|---|
| Unit | Lexer, parser, index, type inference | `@test` functions run by `c3c test`, with a tracking allocator to detect leaks (ADR-0004) |
| Protocol | JSON-RPC round trips (`initialize`, `didOpen`, `completion`, ...) | A test runner written in C3 starts the server binary and replays scripted exchanges over stdin and stdout |
| Regression | Parsing the whole standard library | Every file of `lib/std` parses without syntax errors (ADR-0001) |

End-to-end checks in Neovim are manual: they are the "done when" conditions of the roadmap.

### Acceptance criteria

- [x] `mise run test` runs all three layers
- [x] CI runs `mise run test` on macOS and Linux

### Dependencies

- REQ-CORE-001, ADR-0004

## REQ-OPS-004: Build and distribution

| Item | Value |
|------|-------|
| ID | REQ-OPS-004 |
| Priority | Must |
| Status | Draft |

### Description

- `project.json` at the repository root defines the executable target `ccu-lsp`; `mise run build` runs `c3c build`.
- Pushing a version tag makes GitHub Actions build release binaries for macOS (arm64, x86_64), Linux (x86_64) and Windows (x86_64) and attach them to a GitHub Release. CI runs the unit and protocol tests on all three operating systems.
- Users install a release binary directly or with mise's `github:` backend.
- The README has a Neovim setup example using `vim.lsp.config`. Registering with nvim-lspconfig comes after v0.1. No editor extensions (VS Code, etc.).

### Acceptance criteria

- [x] `mise run build` produces the `ccu-lsp` binary
- [x] A tag push publishes the three release binaries
- [x] A tag push also publishes the Windows binary, and CI runs the tests on Windows
- [x] The README's Neovim example starts the server

### Dependencies

- None
