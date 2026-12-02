# Known limitations (v0.1)

Gaps accepted for v0.1. Each entry names where it would be fixed.

## Parser (REQ-CORE-001)

- Kept as source ranges (`Span`), not parsed: doc contract expressions (`@require`, `@ensure`), attribute arguments, array lengths and generic arguments inside types, bitstruct bit ranges, top-level `$assert` / `$include` / `$exec`, the body of `asm { }`
- Differences from c3c:
  - An unclosed `(` ends the statement at the next `;` (outside `for` headers), so `foo(;` does not swallow the statements after it
  - An extra `;` after a call with a trailing body (`@pool() { ... };`) is accepted (c3c reports an error)
  - Not checked: single-statement bodies spanning lines, fallthrough cases separated by blank lines, duplicate designators in initializers
- `Foo{int}{1}` is read as two generic argument lists, as in c3c; a typed compound literal needs `(Foo{int}){1}`

## Index and name resolution (REQ-PROJ-001, REQ-FEAT-001)

- The standard library and workspace are indexed synchronously before the `initialize` response (about 0.2-0.3 s for the standard library); the threads of ADR-0003 come with REQ-PROJ-003
- Only the first entry of `workspaceFolders` is used; Windows paths are not supported
- The name under the cursor is taken from tokens, not from the AST
- Not resolved:
  - The module part of a qualified name (`io` in `io::printn`)
  - Parameters and locals inside lambdas, and statements nested in expressions
  - Members of call results (`f().x`) and of generic receivers (`List{int}.x`): needs type inference (REQ-CORE-006, v0.2)
- Unqualified names from modules that are not imported are not offered; qualified names are, even without an import

## Completion (REQ-FEAT-001)

- The cursor context is read from tokens, so broken statements work; member completion after `.` needs a plain name whose type is written (type name, typed local, parameter or global, `self`)
- Nothing is offered for:
  - `f().`, `a[i].`, `a.b.` and element types of generic receivers: needs type inference (REQ-CORE-006, v0.2)
  - `Type::` type properties
  - `@param` names inside doc contracts
- Declarations of `module m @private;` sections are still offered
- Locals inside lambdas and nested expressions are missed, as in name resolution
- Items have no `sortText`; the editor orders them. At most 500 items are returned (`isIncomplete` is then true)

## Diagnostics

- Only the own parser's syntax errors are published; `c3c` diagnostics on save (REQ-PROJ-003) are not implemented
