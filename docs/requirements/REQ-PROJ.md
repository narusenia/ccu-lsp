# PROJ requirements (projects, standard library, diagnostics)

## REQ-PROJ-001: Project source discovery

| Item | Value |
|------|-------|
| ID | REQ-PROJ-001 |
| Priority | Must |
| Status | Draft |

### Description

When the workspace root has a `project.json`, index every file matched by its `sources` (`dir/**`, `dir/*`, `dir/*.c3`, a directory or a file). Without one, index the `.c3` and `.c3i` files under the workspace root. When the client sends no workspace root, index the `.c3` and `.c3i` files next to each opened file (not recursively).

Code under target-dependent `$if` branches is indexed for every branch; duplicate definitions are allowed.

### Acceptance criteria

- [x] Symbols from all project sources are available after initialization
- [x] A single file without `project.json` works

### Dependencies

- REQ-CORE-001

## REQ-PROJ-002: Standard library discovery

| Item | Value |
|------|-------|
| ID | REQ-PROJ-002 |
| Priority | Must |
| Status | Draft |

### Description

Find the standard library from the `Installed directory` line of `c3c --version` (`<dir>/lib/std`). The `stdlibPath` key overrides it (REQ-OPS-001).

### Acceptance criteria

- [x] `import std::io;` resolves without configuration when `c3c` is on `PATH`
- [x] The override path is used when set

### Dependencies

- None

## REQ-PROJ-003: Compiler diagnostics through c3c

| Item | Value |
|------|-------|
| ID | REQ-PROJ-003 |
| Priority | Must |
| Status | Draft |

### Description

On `didOpen` and `didSave`, run `c3c` with `-C --lsp` (`build` with `project.json`, `compile` with the file set otherwise) and parse its `LSPERR|severity|"path"|line|col|"message"` lines (ADR-0002). On save, compiler results replace the own parser's syntax errors for that file. A new save kills a running `c3c` and starts again.

Output format (c3c 0.8.6): written to stderr, exit code 0 even with errors, each line prefixed with `> `, framed by `> BEGINLSP` and `> ENDLSP-OK` / `> ENDLSP-ERROR`. Lines and columns are 1-based; columns count bytes. Severities are `error`, `warn` and `note`. After a lexer error the `ENDLSP` line is missing. With `project.json` the server runs `c3c build -C --lsp --path <root>`.

Limits:

- `c3c` only reads files from disk, so unsaved changes are not checked by the compiler
- Semantic analysis stops at the first error, so at most one type error is reported per run (syntax errors can be several)

### Acceptance criteria

- [x] Errors and warnings from `c3c` appear at the right positions after save
- [x] Only one `c3c` process runs at a time

### Dependencies

- REQ-CORE-004

## REQ-PROJ-004: `.c3l` dependency libraries

| Item | Value |
|------|-------|
| ID | REQ-PROJ-004 |
| Priority | Should |
| Status | Draft |

### Description

Index libraries found in `dependency-search-paths` (`.c3l` zip archives). Target: v0.2.

### Acceptance criteria

- [x] Symbols from a `.c3l` dependency resolve (`test/protocol/cases/c3l_library.case`)

### Dependencies

- REQ-PROJ-001

## REQ-PROJ-005: Own diagnostics for unresolved symbols

| Item | Value |
|------|-------|
| ID | REQ-PROJ-005 |
| Priority | Should |
| Status | Draft |

### Description

`c3c` reports at most one semantic error per run (REQ-PROJ-003). Report, from the own index and type inference, identifiers that resolve to nothing and members that do not exist on a resolved type, on `didChange`. Only report when resolution is certain (the type is known and complete); never guess. Full type checking stays with `c3c` (ADR-0001). Target: v0.2.

### Acceptance criteria

- [x] An unknown identifier and an unknown member are reported without saving
- [x] No false positives on the bundled standard library (`test/unit/index/check_test.c3`)

### Dependencies

- REQ-CORE-006
