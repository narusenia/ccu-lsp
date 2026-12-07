# CORE requirements (parser, index, runtime)

## REQ-CORE-001: Error-tolerant parser written in C3

| Item | Value |
|------|-------|
| ID | REQ-CORE-001 |
| Priority | Must |
| Status | Draft |

### Description

A hand-written recursive descent parser for c3c 0.8.x syntax. It must keep producing declarations after syntax errors, because code being edited is usually broken. Grammar reference: `resources/grammar/grammar.y` and the parser in `c3lang/c3c` (ADR-0001).

### Acceptance criteria

- [x] Every file of the bundled standard library parses with zero syntax errors (run as a regression test)
- [x] Recovery synchronizes on statement and declaration boundaries (`;`, `}`, `fn`, `struct`, ...) and keeps the declarations after a broken one
- [x] Doc contracts (`<* ... *>`) are parsed, including `@param`, `@return`, `@require`, `@ensure`
- [x] Compile-time constructs (`$if`, `$for`, `$switch`), macros and generics (`{}`) are parsed; their expansion is not required

### Dependencies

- None

## REQ-CORE-002: Document synchronization and re-parsing

| Item | Value |
|------|-------|
| ID | REQ-CORE-002 |
| Priority | Must |
| Status | Draft |

### Description

Use incremental text synchronization. On each change, re-parse the whole file (no incremental parsing). Changes to a file's symbols replace that file's entries in the symbol table; dependent files are re-analyzed lazily when a request needs them.

### Acceptance criteria

- [x] `textDocumentSync` is `Incremental`
- [x] Syntax errors from the own parser are published on `didChange`

### Dependencies

- REQ-CORE-001

## REQ-CORE-003: Position encoding

| Item | Value |
|------|-------|
| ID | REQ-CORE-003 |
| Priority | Must |
| Status | Draft |

### Description

Positions are UTF-8 byte offsets internally. Use `utf-8` when the client offers it in `general.positionEncodings` (Neovim does); otherwise convert to and from UTF-16.

### Acceptance criteria

- [x] Positions are correct for lines containing non-ASCII text, with both encodings

### Dependencies

- None

## REQ-CORE-004: Three-thread concurrency model

| Item | Value |
|------|-------|
| ID | REQ-CORE-004 |
| Priority | Must |
| Status | Draft |

### Description

A reader thread, a main thread and a diagnostics thread, connected by channels (ADR-0003). Only the main thread touches documents and the index.

### Acceptance criteria

- [x] `$/cancelRequest` is honored between units of work
- [x] The editor stays responsive while `c3c` runs
- [x] No locks around documents or the index

### Dependencies

- None

## REQ-CORE-005: Arena-based memory management

| Item | Value |
|------|-------|
| ID | REQ-CORE-005 |
| Priority | Must |
| Status | Draft |

### Description

Each document owns an arena holding its tokens, AST and symbols; a re-parse builds a new arena and frees the old one. Per-request data uses the temp allocator (`@pool`) (ADR-0004).

### Acceptance criteria

- [x] Memory stays flat over a long editing session (no growth per edit)
- [x] Tests run with a tracking allocator and report zero leaks

### Dependencies

- REQ-CORE-002

## REQ-CORE-006: Type inference for member completion

| Item | Value |
|------|-------|
| ID | REQ-CORE-006 |
| Priority | Must |
| Status | Draft |

### Description

Resolve the type of an expression before `.` well enough for member completion, hover and go to definition. When the type cannot be inferred, fall back to every identifier valid at that position.

Supported:

- Explicit types of variables, parameters and fields
- `var x = expr` from the initializer: function and method return types, literals, struct initializers, casts
- Methods (`fn void Foo.bar(&self)`) gathered per type, including methods defined in other modules
- Generic instantiation (`List{int}`): substitute parameters into member and return types
- Automatic pointer dereference, the value type of optionals (`Foo?`), `typedef` and `alias`
- Interface methods for `any` and interface-typed values
- Initializers: the type a `{` expects, from a cast (`(Foo){`), a compound literal (`Foo {`), a declaration or assignment, `return`, a call argument or an enclosing designator (`.field = {`), or a positional element of another initializer; it gives the fields after a designator `.`
- Expected types: an enum type expected after `=`, `==`, `!=`, `return`, `case`, in an argument or in an initializer puts its values first

Not supported:

- Types that depend on macro expansion
- Compile-time evaluation (`$typeof`, etc.)
- Return types of overloaded operators other than `[]` (`@operator([])` is followed for subscripts and `foreach`)

### Acceptance criteria

- [x] Each supported case above has a test that completes the expected members (`inferred_members`, `initializer_fields` and `expected_types` in `test/unit/features/completion_test.c3`)

### Dependencies

- REQ-CORE-001, REQ-PROJ-002
