---
name: c3
description: Write, read, fix and build C3 code (c3-lang.org, c3c 0.8.x) without falling back on C, Rust, Zig, Go or C++ habits. Use whenever a task touches .c3 / .c3i files, project.json for c3c, the c3c compiler, or the C3 standard library — before writing any C3, and when a c3c error needs explaining.
---

# C3 (c3c 0.8.x)

C3 looks like C but is not C. Most mistakes come from guessing syntax or stdlib APIs from another language. Everything here was verified with c3c 0.8.6.

## Workflow

1. Before writing, read the reference for each feature you use (table below). Do not guess an API: check `references/stdlib.md`, then the installed stdlib (`$(dirname $(which c3c))/lib/std`, or `c3c --version` → `Installed directory`).
2. After writing, check it: `c3c compile -C file.c3` (one file) or `c3c build` in a project. Run with `c3c compile-run file.c3 -- args`.
3. When c3c reports an error, search `examples/errors/` for the message: each file there is a wrong habit, its fix, and the exact error text (`grep -rl "<message part>" examples/errors`).

## Where to look

| Topic | Read |
|---|---|
| Functions, statements, `switch`, modules and imports, naming rules | `references/syntax.md` |
| Integer types, casts, structs, enums, arrays and slices, strings, `alias` / `typedef`, `any` | `references/types.md` |
| Optionals `T?`, faults (`excuse`), `!` `!!` `??`, `if (catch ...)`, `defer` | `references/errors-optionals.md` |
| Heap, allocators, temp allocator and `@pool`, arenas, leak checks | `references/memory-allocators.md` |
| `<* *>` doc contracts, `@require` / `@ensure`, `assert` | `references/contracts.md` |
| Generics `{}`, methods, interfaces, operator overloading | `references/generics.md` |
| Macros, `$if` / `$for`, reflection, attributes, `@feat` | `references/macros.md` |
| `c3c` commands, `project.json`, tests, libraries, calling C | `references/c3c-cli.md` |
| io, String / DString, List / HashMap, files and paths, process, json, threads | `references/stdlib.md` |

A project skeleton that builds and tests is in `templates/project/`.

## Idiomatic shape

```c3
module idioms;
import std::io, std::collections::list;

excuse PARSE_FAILED;                       // a fault; not an enum, not an exception

struct Counter { int total; }
fn void Counter.add(&self, int n) => self.total += n;   // method: fn Type.name(&self)

fn int? parse(String s)                    // `int?` = int or a fault
{
	int? n = s.to_int();
	if (catch n) return PARSE_FAILED~;     // `~` turns a fault into an optional result
	return n;
}

fn void main()
{
	List{int} values;                      // generics use {}, not <>
	defer values.free();
	foreach (s : (String[]){ "1", "2", "3" }) values.push(parse(s)!!);
	Counter c;
	foreach (v : values) c.add(v);
	io::printfn("total %d", c.total);
	if (catch err = parse("x")) io::printfn("failed: %s", err == PARSE_FAILED);
	@pool()                                // temp allocations freed at the end of the block
	{
		io::printn("a".tconcat("-").tconcat("b"));
	};
}
```

Full version: `examples/smoke/idioms.c3`.

## Habits that break C3

Each line: wrong habit → correct C3. Exact errors are in `examples/errors/`.

### Declarations and statements

- C function `int f(int a)` → `fn int f(int a)`. Short body: `fn int f(int a) => a + 1;`
- `int a[3];` → `int[3] a;`. `int a, b = 4;` → one variable per declaration
- `var x = 1;` in a normal `fn` → write the type. `var` only works in macros and lambdas
- `p->x` → `p.x` (`.` dereferences pointers)
- `if (c) a(); else { ... }` → braces on every branch once there is an `else`; `else if` needs braces too
- `switch` cases do not fall through; use `nextcase;` to fall through. Not `fallthrough`
- `for (int i = 0, j = 0; ...)` → `for (int i = 0, int j = 0; ...)`
- No overloading of functions or methods: use different names, default arguments, or a macro
- Named arguments must be in declaration order: `f(w: 4, h: 5)`
- Functions from other modules need their last module name: `io::printn`, `geom::area()`. Methods do not: `list.push(x)`
- Constants are `UPPER_CASE`, types `PascalCase`, functions and variables `snake_case`; the compiler enforces it

### Types and conversions

- Mixed-width or int→float arithmetic often needs an explicit cast: `(long)a + b`, not `long g = a + b;`
- Narrowing needs a cast: `(uint)x`. Sizes and lengths are signed `sz` (`usz` still exists)
- Arrays do not decay to pointers: `&arr` or `arr[..]` for a slice
- C `m[2][3]` is C3 `int[3][2] m`. `int[2][3]` is three `int[2]`
- `0777` is decimal 777 (no octal shorthand); use `0o777`
- Enum values: `Color.RED` or `RED`, not `Color::RED`. No `enum { A = 1 }`: use `constset` for explicit values. Convert with `.ordinal` / `(int)e` / `(Color)n`
- Type properties use `::`: `int::max`, `Foo::size`, `Color::values`. Not `sizeof(Foo)`, `Foo.sizeof`, `int.max`
- C's `typedef` is `alias`. C3's `typedef` makes a distinct type (literals need a cast unless `@constinit`)
- `String` is a slice (`char[]`), not NUL-terminated. `ZString` is the C string; convert with `(ZString)s` / `z.str_view()`
- `"a" + "b"` does not exist: `s.tconcat(t)`, `string::tformat(...)`, or a `DString`

### Errors and optionals

- No exceptions, no `try { }`, no Rust `?`, no Zig `try expr`. A function that can fail returns `T?`
- Declare faults with `excuse A, B;` (older code: `faultdef`). Not `enum E : fault`
- Return a fault with `return A~;` (the `~` is required)
- Propagate with `f()!` (only inside a function that itself returns an optional). Force with `f()!!`. Default with `f() ?? 0`
- Unwrap: `if (try v = f())` / `if (catch err = f())`. `if (opt)` is an error
- An optional result cannot be ignored: handle it or `(void)f();`
- `main` cannot return an optional

### Memory

- Allocation functions take an allocator: `string::format(mem, ...)`, `s.split(mem, ",")`, `file::load(mem, path)`. `mem` is the heap. The `t`-prefixed versions use the temp allocator: `tformat`, `tsplit`, `tconcat`, `treadline`, `file::load_temp`
- Temp allocations must happen inside `@pool() { ... };` (note the `;`) or they live until program exit. Do not return temp memory out of its `@pool`
- `mem::new(Foo)` returns `Foo*`; free with `free(p)`. Heap `String`s are freed with `s.free(mem)` or `free(s)`. Containers: `.free()`; `defer` it

### Generics, methods, interfaces

- `List{int}`, not `List<int>`. Generic functions are never inferred from arguments: `sum{int}(list)`
- Declare type parameters as `<Type>` style names (not single letters); value parameters `UPPER_CASE`
- No `impl`, `trait`, `this`. Methods: `fn void Foo.bar(&self)`; call `foo.bar()` or `Foo.bar(&foo)`
- Interfaces: `interface Shape { fn double area(); }`, implement with `struct Circle (Shape) { ... }` and mark each implementing method `@dynamic`. Store `&circle` in a `Shape`; never `Shape*`
- Operators: `fn Vec Vec.add(self, Vec o) @operator(+)`; define `==` and `<`, not `!=`

### Macros and compile time

- Macros that take `#expr` or a trailing body are named `@name`
- `$assert cond : "msg";`, not `$assert(cond, "msg")`. `$for ...: ... $endfor`, no braces
- No top-level `$if`: mark declarations with `@feat(NAME)`

### stdlib and tooling

- `io::printn` (line), `io::printfn` (formatted line), `io::print`, `io::printf`. Not `println`, `printf` without `io::`
- `%d` for every integer type (no `%u`, `%lu`); `%s` for strings and anything printable. Format strings are checked at compile time
- `s.len` is a field, not `s.len()`
- `io::printn(3.75)` prints `3.750000`; use `io::printfn("%.2f", x)` for a fixed format
- `import std::thread;` (not `threads`), `import std::collections::list;` / `std::collections::map;`
- `c3c build` writes executables to `out/` unless `project.json` sets `"output"`
- Program arguments after `--`: `c3c compile-run main.c3 -- a b`

## Docs versus compiler

The online docs lag behind the compiler in places. Where they disagree, trust c3c 0.8.6 and this skill. Current names since 0.8.5: `excuse`, `constset`, `attrmacro`, `@feat` / `$feat` (older: `faultdef`, `constdef`, `attrdef`, top-level `@if`, `$feature`). Removed: `distinct`, `def`, `.nameof`.

## Re-verifying

`bash examples/check.sh` compiles and runs every example and checks every error example against the installed c3c. Run it after upgrading c3c.
