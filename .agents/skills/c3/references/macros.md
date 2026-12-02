# Macros, compile time, reflection, attributes

Scope: `macro`, `#`/`$` parameters, trailing bodies, `$if`/`$for`/..., reflection, `$embed`/`$exec`/`$expand`, attributes, `@feat`. Verified with c3c 0.8.6.

Examples: `examples/macros/`. Wrong-habit errors: `examples/errors/macro_*.c3`.

## What does not exist

- No preprocessor: no `#define`, `#if`, `#ifdef`, `#include`. Use `macro`, `const`, `alias`, `@feat`, `$if` (inside functions), `import`.
- No `sizeof`, `typeof`, `static_assert`, `constexpr`, `comptime`, `name!(...)` calls, `#[attr]`, `__attribute__`.
- No macro overloading by arity ("would shadow a previous declaration"). Use default args, `a = ...` optional args, or raw vaargs `...`.
- No top-level `$if` and no global `$`-variables. Top level uses `@feat` / `@if` / `const`.
- Removed in 0.8.0 (do not write): `$sizeof`, `$alignof`, `$nameof`, `$qnameof`, `$extnameof`, `$offsetof`, `$kindof`, `$vacount`, `$vatype`, `$vaconst`, `$vaexpr`, `$vasplat`, `$typeof`/`$typefrom` (now `$Typeof`/`$Typefrom`), `Type.sizeof`/`Type.typeid`/`.nameof`/`.kindof` (now `Type::size`, `Type::typeid`, `Type::name`, `Type::kind`).

## `macro` vs `fn`

- `fn`: a real function, typed parameters, callable through pointers.
- `macro`: inlined at every call site; parameters may be untyped; return type optional (must be consistent).
- Naming rule: a macro that has any `#expr` parameter or a trailing `@body` **must** be named `@name`, and is called `@name(...)`. `$` params and raw `...` vaargs do not require `@`.

```c3
macro square(x) => x * x;                    // no # / @body: plain name
macro int @twice(#expr) { #expr; return #expr; }   // #expr re-evaluated each use
macro void @swap(#a, #b)
{
	var tmp = #a;
	#a = #b;
	#b = tmp;
}
macro sz size_plus($Type) => $Type::size + int::size;
```
File: `examples/macros/macro_basics.c3`

Parameter kinds:

| Form | Meaning |
|---|---|
| `x`, `int x` | evaluated once at the call, like a function arg |
| `#expr` | unevaluated expression, re-evaluated at every use (`@twice(c++)` increments twice) |
| `$n`, `int $n` | compile-time constant; a runtime value fails ("A compile time parameter must always be a compile-time constant value") |
| `$Type` | a type |
| `...` | raw vaargs: `$vaarg.len`, `$vaarg[i]`, `$vaarg[^1]`, splat `...$vaarg` (`examples/macros/misc.c3`) |
| `a = ...` | optional; test with `$defined(a)` |

- Missing `@`: "Expression parameters are not allowed in function-like macros. Prefix the macro name with '@'." / "Names of macros with a trailing body must start with '@'."
- Calling without `@`: "'twice' could not be found, did you perhaps want '@twice'?".
- `var` declarations (`var tmp = #a;`) are allowed in macros; in a plain `fn` they need `@safeinfer`.
- A macro that only uses `$` params and only returns is folded at compile time:

```c3
macro long @fib(long $n)                     // $n must be compile-time constant
{
	$if $n <= 1:
		return $n;
	$else
		return @fib($n - 1) + @fib($n - 2);
	$endif
}
```
File: `examples/macros/macro_basics.c3` (`const long FIB10 = @fib(10);`)

- `$stringify(#expr)` gives the source text of an argument.

## Trailing bodies

Declare `; @body(params)` after the normal parameters. At the call site, pass typed names after `;`, then a block, then `;`.

```c3
macro @each(arr; @body(idx, val))
{
	for (sz i = 0; i < arr.len; i++) @body(i, arr[i]);
}
```
```c3
	@each(arr; sz i, int v) { io::printf("[%d]=%d ", i, v); };
```
File: `examples/macros/trailing_body.c3`

- Macro methods: `macro Counter.bump(&self, int by = 1) { self.n += by; }` called `c.bump()`.

## Compile-time statements

Rule: `$if cond:` ... `$else` ... `$endif`. Colon after the head, `$end...` closer, no braces. Conditions must be compile-time constants ("Compile time evaluation requires a compile time constant value.").

```c3
	$for var $i = 0; $i < 3; $i++:           // colon, no braces
		io::printf("%d ", $i);
	$endfor
	io::printn();
	$foreach $c : Color::values:
		io::printf("%s ", $c);
	$endforeach
	io::printn();
	$assert Color::len == 3 : "three colors";   // not $assert(x, "msg")
```
File: `examples/macros/compile_time.c3`

- `$switch $x:` / `$case V:` / `$default:` / `$endswitch`; `$switch:` with no value acts like an if-chain.
- `$for (...) {` fails: "Expected ':'.".
- `$assert cond : "msg";` (also `$assert(cond);`). `$assert(cond, "msg")` fails: "Expected ')'.".
- `$error "fmt %s", args;` aborts compilation with the message. Typical use: reject bad macro input in a `$default` branch.
- `$echo expr;` prints during compilation (as `c3c: ...`).
- `&&&` / `|||`: compile-time and/or that do not type-check the skipped side, e.g. `$defined(Point.y) &&& Point.y::size > 4`.
- `$`-variables are local to a function/macro and hold only constants ("You can only assign constants to a compile time variable."). `var $x = 0;` at top level fails.
- `+++` concatenates compile-time strings/arrays. `$switch:`, `+++`, `$assert(cond);` are shown in `examples/macros/misc.c3`.

## Reflection

Rule: **type** properties use `::` (`int::size`, `Foo::members`). **Value/member** reflection uses `$reflect(expr).prop`. `$Typeof(expr)` gives a type usable in type slots.

```c3
macro void dump(value)
{
	var $Type = $Typeof(value);
	io::printf("%s{", $Type::name);
	$foreach $m : $Type::members:
		io::printf(" %s=%s", $m.name, value.$m);   // value.$m reads the member
	$endforeach
	io::printn(" }");
}
```
```c3
	io::printfn("%d %d %d", Point::size, Point::alignment, Point::members.len);
	io::printfn("%s %s", Point::name, Point::qname);
	io::printfn("%d %d %d", $reflect(Point.y).offset, $reflect(p.x).size, @sizeof(p));
```
File: `examples/macros/reflection.c3`

Type properties (0.8.6): `size`, `alignment`, `name`, `qname`, `cname`, `kind` (`TypeKind`), `typeid`, `len`, `min`/`max`, `inner`, `parent`, `members`, `methods`, `values`, `params`, `returns`, `param_struct`, `has_equals`, `is_ordered`, `is_substruct`, `tags`, `get_tag(...)`/`has_tag(...)`, `from_ordinal`, `lookup_field`, generic: `is_generic(...)`, `generic_qname`, `generic_args`.

- `$reflect(x)` props: `name`, `qname`, `cname`, `offset`, `alignment`, `size`, `bitoffset`, `bitsize`, `param_struct`, `tags`, `get_tag`. Shortcuts: `@sizeof(x)`, `@alignof(x)`, `@kindof(x)`.
- `members` / `methods` are compile-time untyped lists: index them or `$foreach` them; they cannot be passed to `printf` whole.
- A value has no `::`: `p.x::typeid` fails; use `$Typeof(p.x)::typeid`.
- Field access by reflection: `value.$m` and `value.$m = x` (0.8.1+); `value.$eval("name")`.
- `$Typefrom("int")` / `$Typefrom(id)` turns a string or constant typeid into a type.
- `$defined(expr, ...)`: true if every expression is valid. Works for fields, methods, calls with args, declarations (`$defined(int a = "x")` is false). Syntax errors inside still fail compilation.
- Tags: `struct Point @tag("doc", "2d point")`, read with `Point::get_tag("doc")` / `$reflect(Point.x).get_tag("unit")`.
- `Type::methods` depends on registration order at top level; safe inside functions.

## Embedding and code generation

```c3
const char[*] SELF = $embed("attributes.c3");            // path relative to this file
$expand(`fn int generated() => 42;`);                   // string -> code
```
File: `examples/macros/attributes.c3`

- `$embed(path)`: bytes of a file as `char[*]`. c3c 0.8.6 resolves the path relative to the source file.
- `$expand(string)` (0.8.0+): compile a constant string as code. Opaque to IDEs; use sparingly.
- `$include("file.c3")` needs `--trust=include` or `--trust=full`; `$exec(cmd, args, stdin)` needs `--trust=full` ("'$exec' not permitted, trust level must be set to '--trust=full' to permit it."). Prefer `$embed` for data.

## Attributes

- Built-ins seen often: `@inline`, `@noinline`, `@builtin` (callable without module prefix), `@nostrip`, `@align(n)`, `@deprecated("msg")`, `@dynamic`, `@optional`, `@operator(...)`, `@tag(k, v)`, `@weak`, `@export`, `@private`/`@local`, `@test`.
- Unknown names fail: `@always_inline` → "This is not a known valid attribute name.".
- `@inline` also works at a call site: `add(1, 2) @inline`.
- User attribute groups: `attrmacro @Name = @a, @b;`, optionally with params. `attrdef` is the pre-0.8.5 name and still compiles; write `attrmacro`.

```c3
attrmacro @Hot = @inline, @nostrip;          // attribute alias ("attrdef" still accepted)
attrmacro @Aligned(x) = @align(x);
struct Blob @Aligned(16) { int a; }

macro int @clamp_add(int a, int b) @builtin => a + b > 10 ? 10 : a + b;
```
File: `examples/macros/attributes.c3`

## Conditional compilation: `@feat`, `$feat`, `@if`

Since 0.8.3, non-generic top-level declarations are gated with `@feat(...)`, which takes **feature names only** combined with `|`, `&`, `!`, parentheses; commas mean "any"; repeated `@feat` means "all". Built-in features include `WIN32`, `LINUX`, `MACOS`, `POSIX`, `AARCH64`, `BIG_ENDIAN`, `LIBC`, ...; user features come from `-D NAME`.

```c3
fn void only_posix() @feat(POSIX) { io::printn("posix"); }
fn void only_win() @feat(WIN32) { io::printn("win"); }   // removed on non-Windows
const String OS = $feat(WIN32) ? "windows" : "not windows";
```
File: `examples/macros/attributes.c3`

- `@feat(POSIX && MACOS)` fails ("Arbitrary expressions are only valid when using `@if`."). Write `@feat(POSIX & MACOS)`.
- `@feat(env::POSIX)` fails ("A feature name cannot have a path"). Write `@feat(POSIX)`.
- `@if(env::WIN32)` on a non-generic declaration still compiles but is deprecated ("Top declaration '@if' is deprecated except for generic declarations, please use '@feat' instead."). `@if(cond)` remains the tool for generic members (see `generics.md`).
- `$feat(...)` is the expression form (same syntax since 0.8.5); `$feature` is deprecated.
- A declaration removed by `@feat` is invisible: `$defined(only_win)` is false.
- `module foo @feat(LINUX);` gates a whole module section (`examples/macros/misc.c3`).
- Inside functions, use `$if $feat(POSIX): ... $endif`.
