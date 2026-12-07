# Known limitations (v0.3)

Gaps accepted for v0.3. Each entry names where it would be fixed.

## Parser (REQ-CORE-001)

- Kept as source ranges (`Span`), not parsed: broken doc contract lines, attribute arguments, array lengths and generic arguments inside types, bitstruct bit ranges, top-level `$assert` / `$include` / `$exec`, the body of `asm { }`
- Differences from c3c:
  - An unclosed `(` ends the statement at the next `;` (outside `for` headers), so `foo(;` does not swallow the statements after it
  - An extra `;` after a call with a trailing body (`@pool() { ... };`) is accepted (c3c reports an error)
  - Not checked: single-statement bodies spanning lines, fallthrough cases separated by blank lines, duplicate designators in initializers
- A block cut off by an unclosed `{` keeps the statements before the cut, at every level; a statement that still needs tokens after its block (`do { } while`) is dropped
- `Foo{int}{1}` is read as two generic argument lists, as in c3c; a typed compound literal needs `(Foo{int}){1}`

## Index and name resolution (REQ-PROJ-001, REQ-FEAT-001)

- The standard library and workspace are indexed synchronously before the `initialize` response (about 0.2-0.3 s for the standard library, plus `c3c --version`); the reader and diagnostics threads of ADR-0003 are in place, but indexing still blocks the first responses
- Without a workspace root, opening a file indexes its directory (not recursively) synchronously, once per directory; a directory with many `.c3` files delays that first response
- Only the first entry of `workspaceFolders` is used
- `.c3l` libraries (REQ-PROJ-004): only the project-level `dependencies` and `dependency-search-paths` are read (not target-level keys or `--lib`); every source file of a library is indexed, not only its manifest `sources`; a zipped library is extracted to `$TMPDIR/ccu-lsp/c3l/<file name>` (`%TEMP%` on Windows) at each start, so two servers starting at once may race
- The name under the cursor is taken from tokens, not from the AST
- Not resolved:
  - The module part of a qualified name (`io` in `io::printn`)
  - Parameters and locals inside lambdas, and statements nested in expressions
- Unqualified names from modules that are not imported are not offered; qualified names are, even without an import

## Type inference (REQ-CORE-006)

- Not inferred: the index variable of `foreach (i, x : ...)`, overloaded operators other than `[]` (`@operator([])`), function pointer calls, macro results without a written return type, `$typeof`
- A `foreach` variable is not inferred while a body without braces does not parse (`foreach (x : list) x.`): the whole statement is dropped; a `{ }` body recovers
- Receivers in broken statements are read from tokens: names, `.member`, calls, subscripts, groups, `!`/`!!` and string literals; casts and initializers are only inferred through a `var` initializer
- A type alias of a pointer or array type (`alias PtrFoo = Foo*`) has no members
- Interface methods are completed with the Function kind: they have no receiver type

## Completion (REQ-FEAT-001)

- The cursor context is read from tokens, so broken statements work
- Nothing is offered for:
  - `Type::` type properties
  - `@param` names inside doc contracts
- Declarations of `module m @private;` sections are still offered
- Inside initializers, the expected type is not found for positional elements after a designator, or for arguments of calls whose callee is not inferred; a generic compound literal is written `(Foo{int}){ ... }`, as c3c requires
- Enum values are offered first after `=`, `==`, `!=`, `return`, `case` and in arguments and initializers whose expected type is an enum; not after other operators (`<`, `&&`)
- Locals inside lambdas and nested expressions are missed, as in name resolution
- Items have no `sortText`; the editor orders them. At most 500 items are returned (`isIncomplete` is then true)

## Signature help (REQ-FEAT-002)

- Nothing is shown inside an initializer (`{ ... }`) or a subscript within the arguments
- After a named argument, an argument without a name is counted by position

## References (REQ-FEAT-002)

- Module path segments (`io` of `io::printn`) do not resolve, so modules have no references
- Uses that type inference cannot follow (see Type inference) are missed
- Only indexed sources are searched

## Workspace symbols (REQ-FEAT-002)

- Only top-level declarations and methods: struct members, enum values and interface methods are not listed
- Matching is a case-insensitive substring, not fuzzy; results are unordered and capped at 500

## Own diagnostics for unresolved symbols (REQ-PROJ-005)

- A name is reported only when it starts with a lowercase letter and is declared nowhere: not in the enclosing function (scopes are ignored) and not as a top-level declaration of any indexed module, imported or not
- A member is reported only on a value whose type is a struct, union or bitstruct without `inline` members, and only when no type on the way had several declarations (`$if` branches)
- Not checked: macro bodies (c3c checks them where they are expanded), files with syntax errors, files importing a module that is not indexed, and everything when the standard library is not indexed
- Unknown types, enum values, constants and compile-time names are left to `c3c`

## Rename (REQ-FEAT-003)

- Renames what references finds (same limits); module names cannot be renamed
- Refused when an edit would fall outside the workspace root and the open documents (standard library, extracted `.c3l` libraries); without a workspace root only open documents are edited
- The new name must lex as one name of the same kind; clashes with existing names are not checked

## Folding ranges (REQ-FEAT-003)

- Comments other than doc contracts, `$if` blocks, initializers and multi-line expressions are not folded
- A range ends on the line of its closing `}`

## Inlay hints (REQ-FEAT-003)

- Types are shown only for untyped variables (`var x = ...`, `foreach` variables) whose type inference succeeds, as written in the declaring source (no alias resolution)
- Parameter names are not shown for named or variadic arguments, `$`/`#` parameters, or an argument that is a name equal to the parameter's; macro trailing bodies and lambdas inside expressions are entered, statements of `$if` branches too
- Hints are not resolved lazily (`inlayHint/resolve`) and carry no tooltip or location

## Semantic tokens (REQ-FEAT-003)

- Comments get no token (the lexer skips them), nor do multi-line string literals
- A name that does not resolve gets no token, except type names (`Foo`, `$Type`), attributes of declarations, and bare enum values (`RED`), which are matched by name against the enums of the visible modules (of the last module of the file). `@name` elsewhere, designators (`.x = 1`) and members of unresolved receivers are not highlighted
- No `full/delta`. Interface methods are methods only where they resolve to the same file; elsewhere they are functions

## Tests

- `mise run check:memory` (2000 edits, REQ-CORE-005) is run by hand, not by `mise run test` or CI; it needs `python3` and measures the malloc heap on macOS, RSS elsewhere
- The protocol case `cancel.case` relies on requests queuing up while `initialize` indexes the standard library synchronously; revisit it when indexing moves off the `initialize` path
- The protocol runner does not escape placeholder values for JSON: paths containing `"` or `\` break the cases

## Diagnostics

- `c3c` checks the saved files only (ADR-0002); its results arrive after the run and replace the own syntax errors of that file even if the buffer was edited meanwhile, until the next change
- `c3c` reports resolved paths, so a file opened through a symlink (for example under `/tmp` on macOS) gets its compiler diagnostics under a different URI
- Without `project.json`, only the opened file is compiled, so its imports of other project files do not resolve; with it, `c3c build` checks the default target only
- `c3c` gives no length: a diagnostic covers the identifier at its position, or one character
- Killing a run stops `c3c` itself; a wrapper script's children keep the output open until they exit
