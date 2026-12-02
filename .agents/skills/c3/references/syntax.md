# C3 syntax: declarations, functions, statements, expressions, modules, naming, comments

Verified with c3c 0.8.6. Every code block is backed by a passing file under `examples/`.
Error messages quoted below are real c3c 0.8.6 output (see `examples/errors/syntax_*.c3`).

## Functions

- Start every function with `fn`, then the return type: `fn int add(int a, int b)`.
  Not `int add(...)` (C), not `fn add(a: int) -> int` (Rust/Zig), not `func` (Go).
- Short body: `fn int sq(int x) => x * x;`.
- Default args: `int h = 2`. Named args: `area(w: 4, h: 5)`.
  - Named args must follow declaration order (`area(h: 5, w: 4)` is an error).
  - Positional args come before named ones.
- No overloading. Two `fn void g(...)` with different params: `'g' would shadow a previous declaration.` Use different names or a macro.
- Varargs:
  - typed `int... xs` (xs is `int[]`), any-typed `args...` / `any... args`.
  - C-style `...` only on `extern fn`.
  - Splat an array/slice/struct into args with `...arr`.
  - A parameter after varargs can only be set by name.
- Function pointer types must be named with `alias`: `alias IntFn = fn int(int);`. Take the address with `&fn_name`.
  A bare function name is not a value. C `int (*cb)(int)` does not parse.
- `main`: `fn void main()`, `fn int main()`, or `fn int main(String[] args)`. `return 0;` in `fn void main()` is an error.
- Methods: `fn void Counter.inc(&self)` (non-null pointer), `fn int Counter.get(self)` (by value), called as `c.inc()`.

```c3
fn int area(int w, int h = 2) => w * h;
fn int sum(int... xs) { int total; foreach (x : xs) total += x; return total; }
alias IntFn = fn int(int);
...
area(w: 4, h: 5);   sum(...arr);   IntFn f = &dbl;
```
`examples/syntax/functions.c3`

## Variables and constants

- Locals and globals are zero-initialized. Opt out with `int x @noinit;`.
- Initialize one variable per declaration. `int a, b = 4;` gives `Multiple variable declarations cannot use initialization.`
- In a `for` init, repeat the type for each variable: `for (int i = 0, int j = 10; ...)`.
  `int i = 0, j = 0` parses `j = 0` as an expression, so you get `'j' could not be found`.
- `var` is only for macros and lambdas. In a normal `fn` you get `Defining a variable using 'var x = ...' is only allowed inside a macro`.
  Write the type. There is no `auto`, `let` or `:=`.
  (`var x @safeinfer = 1;` overrides this. Avoid it.)
- Constants: `const LIMIT = 3;` (untyped) or `const String GREETING = "hi";`. The name must be UPPER_CASE.
- `static int n;` inside a function works as in C.
- No `const` qualifier on types or params. `const char* s` gives `'const' is not allowed here`. Use `@param [in]` contracts.
- No `volatile`. Use the volatile load/store macros instead.

```c3
const LIMIT = 3;
fn int next_id() { static int n; return ++n; }
int scratch @noinit;
for (int i = 0, int j = 10; i < 1; i++, j--) { ... }
```
`examples/syntax/variables.c3`

## Statements

### if / else
- Conditions always need `( )`. `if x > 0 { }` gives `Expected '('.`
- A brace-less body is allowed only on the same line as `if` and only when there is no `else`.
- Once an `else` / `else if` appears, every branch needs `{ }`:
  - `if (c) a(); else { ... }` gives `if-statements with an 'else' must use '{ }' even around a single statement.`
  - `else if (c) a();` gives `An 'else if' must use '{ }' even around a single statement.` (new in 0.8.6)
  - `else a();` gives `An 'else' must use '{ }' ...`
  - A body on the next line without braces gives `The 'then' part of a single line if-statement must start on the same line ...`
- `if (x = f())` is an error (`An assignment in a conditional must have an extra parenthesis`). Write `if ((x = f()))` or use `==`.
- `if (int x = f())` declares a variable scoped to the `if`.

### switch
- Each non-empty `case` ends with an implicit break. Do not write `break;` at the end of a case (it is legal but redundant).
- An empty `case` falls through to the next one (`case 1: case 2: ...`).
- Explicit fallthrough is `nextcase;`. Not `fallthrough` (Go/C++), which gives `'fallthrough' could not be found`.
- `nextcase 3;` jumps to `case 3`. `nextcase default;` jumps to `default`. `nextcase LABEL: value;` targets an outer labelled switch.
- Case ranges: `case 5..9:` (inclusive). Duplicate case values are an error.
- Switch works on strings: `case "a":`.
- `switch { case x < 0: ... }` (no expression) is `switch (true)`. The first true case wins.
- A switch over an enum must handle every value or have `default`:
  `Enum value GREEN was not handled in the switch - either add it or add 'default'.`
- `break` inside a case leaves the switch, not the surrounding loop. Use a labelled break for the loop.

```c3
switch (x)
{
	case 1:
	case 2:
		io::printn("one-or-two");    // implicit break
	case 3:
		io::print("three then ");
		nextcase;                    // explicit fallthrough
	case 4:
		io::printn("four");
	case 5..9:
		io::printfn("range %d", x);
	default:
		break;
}
```
`examples/syntax/control_flow.c3`

### Loops
- `for (init; cond; step)`, `while (cond)` and `do { } while (cond);` work as in C.
- `foreach (x : arr)`, `foreach (i, x : arr)`, `foreach (&p : arr)` (pointer to the element, for mutation), `foreach_r (...)` (reverse).
  Not `for x in arr` (Rust/Python) or `for _, x := range` (Go).
- Element types are inferred. Write the type explicitly if you like: `foreach (int i, int v : a)`.
- `do { ... };` without `while` runs once. It is a breakable block. `do { } ` with no `;` gives `Expected 'while'.`
- There is no `goto`. Use labelled `break`/`continue`, `do LABEL: { ... };` or `defer`.
- Labels go after the keyword and are UPPER_CASE: `for OUTER: (...)`, `while LOOP: (...)`, `switch MAIN: (...)`, `if FOO: (...)`, `do BLOCK: {...};`.
  The C placement `OUTER: for (...)` gives `Expected ';'`.

```c3
foreach_r (i, val : arr) io::printf(" %d:%d", i, val);
foreach (&ref : arr) *ref *= 2;
for OUTER: (int i = 0; i < 3; i++)
{
	for (int j = 0; j < 3; j++) { if (j == 1) continue OUTER; if (i == 2) break OUTER; }
}
do BLOCK: { if (v > 0) break BLOCK; };
```
`examples/syntax/control_flow.c3`

## Expressions and precedence

These differ from C and compile silently, so they are the most dangerous:

| Expression | C meaning | C3 meaning |
|---|---|---|
| `a & 2 == 2` | `a & (2 == 2)` | `(a & 2) == 2` |
| `a + 1 << 2` | `(a + 1) << 2` | `a + (1 << 2)` |
| `0777` | octal 511 | **decimal 777** |
| `x ?: y` | GNU ext | `x ? x : y` |

- Precedence from high to low:
  1. postfix
  2. prefix
  3. `* / %`
  4. `<< >>`
  5. `& | ^` (all the same level)
  6. `?: ??`
  7. `+ -`
  8. comparisons (all the same level)
  9. `&&`
  10. `||`
  11. `?:` ternary
  12. assignment
- Mixing levels that C kept separate needs parentheses. `a | b & c` and `a < b == c < a` give `You need to add explicit parentheses to clarify precedence.`
- Octal is `0o777`.
  Docs say the C `0` prefix "has been removed". In c3c 0.8.6 `0777` compiles without a warning as decimal 777.
- Evaluation order is left to right, both for operands and call arguments.
- Signed overflow wraps. It is not UB.
- `&&expr` takes the address of a temporary: `g(&&7)`. A plain `&7` is an error.
- Adjacent string literals concatenate (`"a" "b"`), as in C.
- The C3 `?` / `!` / `~` / `??` operators belong to Optionals. See `errors-optionals.md`.

```c3
io::printfn("bitand %s", a & 2 == 2);      // true
io::printfn("shift %d", one + 1 << 2);     // 5
io::printfn("zero-prefix %d %d", 0777, 0o777);  // 777 511
```
`examples/syntax/precedence.c3`

## Modules, imports, visibility

- `module a::b;` starts a module section. A file may contain several sections.
  Without a `module` line, the module name comes from the file name, so a file named after a keyword (`bitstruct.c3`) fails to compile.
- Module names are lower_case, `[a-z0-9_]`, and each path segment is at most 31 chars.
  `module Foo;` gives `The module name must consist of only lower case letters, 0-9 and '_'.`
- `import std::io;` uses `::`, not `.`. `import a, b;` imports several modules.
  - Imports are recursive: `import lib;` also brings in `lib::util`.
  - Put imports at the top level of a section, not inside a function.
  - Parent and child modules see each other without importing.
- Prefix rules for imported symbols:
  - Functions, macros, globals and constants need a module prefix. The last path segment is enough: `io::printn`, `util::one()`, `geom::area()`.
    Without it you get `Functions from other modules must be prefixed with the module name, please use geom::area instead.`
  - Types need no prefix (`Box b;`). Add one (`geom::Box`) only to resolve ambiguity.
  - Using a module without importing it gives `... If so please add 'import geom'.`
- Visibility:
  - Declarations are public by default.
  - `@private` means visible only inside the same module, from any of its files.
  - `@local` means visible only in this file / module section.
  - `module foo @private;` changes the default for that section.
  - `import foo @public;` lets the importer see `foo`'s `@private` symbols (but not `@local` ones).
- No `#include` and no `#define`. Use `import`, `const`, `alias` and macros. `#define` gives `Expected the start of a global declaration here.`

```c3
module geom;
struct Box { int w; int h; }
fn int area(Box b) => b.w * b.h;
fn int helper() @private => 42;

module app;
import std::io;
import geom, lib;
...
Box b = { 2, 3 };
io::printfn("area %d", geom::area(b));
```
`examples/syntax/modules.c3`

## Naming rules (enforced by the compiler)

| Kind | Rule | Example | Error when wrong |
|---|---|---|---|
| Types (struct, union, enum, bitstruct, typedef, alias of type) | Uppercase first letter and at least one lowercase letter | `Point`, `HttpCode` | `Names of structs must start with an uppercase letter.` / `... cannot be all uppercase.` |
| Functions, variables, params, members | Lowercase first letter (after optional `_`) | `do_work`, `fooBar` | `A function name must start with lower case ...` / `A variable name cannot start with a capital letter.` |
| Constants, enum values, faults | ALL_UPPERCASE | `MAX_ITEMS`, `RED` | `Names of consts must be all uppercase.` / `Names of enum constants must be all uppercase.` |
| Modules | lower_case | `my_lib::util` | see above |
| Labels | UPPERCASE | `OUTER` | `Expected '('.` for `for outer:` |

- Single-letter type names such as `E` or `T` (in non-generic code) are all uppercase, so they are rejected. Use `Color`, `Pt` and so on.
- A global like `int X = 1;` gives `This looks like a constant variable, did you forget 'const'?`
- `_` alone is not a valid variable name.
- Both snake_case and camelCase compile for functions and variables. The stdlib uses snake_case.

## Comments and doc comments

- `//` line comments. `/* */` comments nest, unlike C.
- `#!` is allowed as the very first line of a file (shebang).
- `<* ... *>` is a doc comment and is parsed:
  - Free text first, then `@param`, `@return`, `@require`, `@ensure`, `@pure`, `@deprecated`.
  - A `@param` name that does not exist is a compile error: `There is no parameter 'y', did you misspell it?`
  - `@require` and `@ensure` are contracts. See `contracts.md`.
- `/** ... */` is just a block comment. It is not documentation and is not checked.

```c3
<*
 Clamp a value to an upper bound.
 @param value : "the input"
 @param max : "the upper bound"
 @require max >= 0
*>
fn int clamp_max(int value, int max) => value > max ? max : value;
```
`examples/syntax/comments.c3`

## Renamed or removed keywords (0.8.x)

- 0.8.5 docs and stdlib use `constset` (old name `constdef`), `excuse` (old name `faultdef`) and `attrmacro` (old name `attrdef`).
  The old names still compile, so expect them in older code and docs.
- 0.8.4 replaced `@if` on non-generic top-level declarations with `@feat(...)`, and `$feature` with `$feat`.
- 0.8.5 removed `distinct` (as a `typedef` alias), `cenum` and `faultset`. `def` (≤0.6) is also gone.
  Use `typedef` (new type) or `alias` (same type).
- 0.8.0 removed enum `+`/`-`, `inline` enums, `.nameof` (use `.description`) and `iXX`/`uXX` literal suffixes.
  It also renamed `$typeof` to `$Typeof`.
