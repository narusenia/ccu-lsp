# Errors, Optionals and defer

Scope: `T?` Optionals, faults, `~` `!` `!!` `??`, `if (try/catch)`, `@ok`/`@catch`, `defer`/`defer try`/`defer catch`.
Verified with c3c 0.8.6.

## Model in one paragraph

C3 has no exceptions, no `Result<T, E>`, no error unions. A fallible function returns an
**Optional** `T?`: either a value or empty with an **excuse** (a value of type `fault`).
Faults are global constants declared with `excuse`. You create an empty
Optional with a trailing `~`, propagate with a postfix `!`, panic with `!!`, default with `??`.

| You want | Rust | Zig | C3 |
|---|---|---|---|
| Fallible return type | `Result<i32, E>` | `E!i32` | `int?` |
| Fail | `Err(E::Bad)` | `error.Bad` | `return BAD~;` |
| Propagate | `f()?` | `try f()` | `f()!` |
| Panic on error | `f().unwrap()` | `f() catch unreachable` | `f()!!` |
| Default | `f().unwrap_or(0)` | `f() catch 0` | `f() ?? 0` |
| Inspect error | `match`/`if let Err(e)` | `f() catch \|e\|` | `if (catch e = f())` |
| No-value fallible | `Result<(), E>` | `E!void` | `void?` |

## Declaring faults

- Use `excuse A, B;` or the block form `excuse { A, B, }`. This is the current name: the docs
  use it since 0.8.5 and every stdlib fault in 0.8.6 is declared with it.
- `faultdef A, B;` is the older name for the same thing. It still compiles in 0.8.x, but only as a
  plain list: `faultdef { A, B }` → `A constant name was expected here`. Do not write it in new code.
- Faults are constants, not enum members: no `fault Name { ... }`, no `enum E : fault`.
- Stdlib faults are module-qualified: `io::FILE_NOT_FOUND`, `NOT_FOUND` (builtin), `mem::OUT_OF_MEMORY`.
- `fault` prints as `module::NAME`; compare with `==`, `switch` on it. An empty `fault` is `{}` and is falsy.

```c3
excuse NEGATIVE, TOO_BIG;
excuse
{
    TIMED_OUT,
    REFUSED,
}

fn int? parse_age(int raw)
{
    if (raw < 0) return NEGATIVE~;   // `~` makes the empty Optional
    return raw;                      // plain value = Optional with a result
}
```
Backed by `examples/errors-optionals/basics.c3`, `examples/errors-optionals/excuse_keyword.c3`.

## Returning a fault

- Do `return BAD~;`. Not `return BAD;` (Rust `Err`, Zig `error.X` habit) → `You need to add a trailing '~' here`.
- Re-raise a caught fault the same way: `if (catch err = x) return err~;`.
- `void?` functions: `return;` / falling off the end is success, `return BAD~;` is failure.

## Handling an Optional

```c3
int a = parse_age(-1) ?? 0;          // default
int b = parse_age(42)!!;             // panic if empty
if (catch err = parse_age(200)) io::printfn("err=%s", err);
if (try v = parse_age(7)) io::printfn("v=%d", v);
```
Backed by `examples/errors-optionals/basics.c3`.

Rules:
- Every Optional must be handled. `int v = f();` → `It is not possible to cast from 'int?' to 'int'.`
- Bare call statement `f();` → `which is an optional and must be handled`. Discard explicitly: `(void)f();`.
  (Functions marked `@maydiscard`, e.g. `File.close`, may be ignored.)
- `if (opt)` is not a null check → `The expression may not be an optional`. Use `if (try opt)`, `if (catch opt)` or `@ok(opt)`.
- `if (catch e = 1)` on a non-optional → `This expression is not optional, did you add it by mistake?`
- `try`/`catch` are only unwrap forms inside `if`/`while` conditions (and `defer try`/`defer catch`).
  No `try { } catch (e) { }` blocks, no Zig prefix `try f()`.

## `!` rethrow

```c3
fn int? two_digits(String s)
{
    int hi = digit(s[0])!;           // unwraps to `int`, or returns the excuse
    int lo = digit(s[1])!;
    return hi * 10 + lo;
}
```
Backed by `examples/errors-optionals/rethrow.c3`.

- `!` is postfix. Not `?` (Rust) → `An expression was expected.`
- Only legal inside a function returning an Optional. In `main` or any non-optional function →
  `Did you intend to use '!!' instead?` `main` itself cannot return `T?`.
- `!` on a non-optional → `No optional to rethrow before '!'`.

## Unwrapping by control flow

- `if (try x)` / `if (try v = expr)`: `x`/`v` is plain `T` inside the block.
- Chain with `&&` only: `if (try a && try b && a < b)`. `||` → parse error `Expected ')'`.
- `if (catch err = x) return err~;` (or `break`/`continue`/`!`) unwraps `x` for the **rest of the scope**.

```c3
int? f = first(xs);
if (catch err = f) return err~;
return f * 2;                        // `f` is plain `int` here
```
Backed by `examples/errors-optionals/unwrap_flow.c3`.

## Builtins

- `@ok(expr)` → `bool`, true if a result is present. Does not unwrap.
- `@catch(expr)` → `fault` (empty `{}` on success). Does not unwrap. Works on `void?` calls.
- `void?` cannot be a variable type → `The use of 'void?' as a variable type is not permitted`. Use `@catch(f())`.
- `@try(var, expr)` exists (assign-or-rethrow) but `var = expr!;` is the idiom.

## Propagation through expressions

- Any Optional operand makes the whole expression Optional: `lookup(1) + lookup(0)` is `int?`.
- Passing an Optional to a normal parameter makes the call Optional, and the **function is not called**
  if an argument is empty; the first excuse (left to right) wins.
- `expr ?? OTHER~` replaces the excuse; `expr ?? OTHER~!` replaces and rethrows.

```c3
int? r = add_one(lookup(0));         // add_one is NOT called
int? w = lookup(0) ?? WRAPPED~;      // replace the excuse
```
Backed by `examples/errors-optionals/propagation.c3`, `examples/errors-optionals/file_resource.c3`.

## defer

- `defer stmt;` / `defer { ... }` runs at scope exit in LIFO order: on `return`, `break`, `continue`, and `!`.
- A `defer` declared *after* the exit point does not run. Register cleanup immediately after acquiring.
- `defer try stmt;` runs only when the function exits with a result (success).
- `defer catch stmt;` / `defer (catch err) stmt;` runs only when exiting with an excuse. This is
  Zig's `errdefer`.
- No `!` inside a defer → `Rethrows are not allowed inside of defers.` Use `!!`, `(void)`, or if-catch. No `return` in a defer either.
- There is no RAII/`Drop`/destructor: if you do not `defer` it, it does not happen.

```c3
fn void? step(bool fail)
{
    defer io::printn("defer always");
    defer try io::printn("defer try");
    defer (catch err) io::printfn("defer catch %s", err);
    if (fail) return FAILED~;
}
```
Backed by `examples/errors-optionals/defer_variants.c3`.

Ownership transfer with `defer catch` (free only on failure, caller owns on success):

```c3
int[] buf = mem::new_array(int, n);
defer catch free(buf);
if (n > 3) return VALIDATION~;
return buf;
```
Backed by `examples/errors-optionals/defer_cleanup.c3`.

## Resources

```c3
File f = file::open(path, "rb")!;
defer (void)f.close();
```
Backed by `examples/errors-optionals/file_resource.c3`.

- Since 0.8.4 `InStream.read`/`File.read` return `0` at end of file; do not wait for `io::EOF`.

## Contrast summary

- **Rust**: no `Result`, no `?`, no `match` on errors, no `.unwrap()`. `T?` + `!`/`!!`/`??`. The error
  is a single `fault` value, not a payload-carrying enum; put extra details in an out-parameter or log.
- **Zig**: no `E!T`, no error sets, no prefix `try`, no `catch |e|`. `errdefer` = `defer catch`.
- **Go**: no `(value, err)` pairs, no `if err != nil`. The Optional carries both.
- **C++/Java/JS**: no exceptions, no `throw`, no `try/catch` blocks.

## Wrong-habit → compiler message (all in `examples/errors/optional_*.c3`)

| Wrong | Fix | c3c says |
|---|---|---|
| `parse(x)?` | `parse(x)!` | `An expression was expected.` |
| `try { } catch (e) { }` | `if (catch e = f())` | `'try' can only be used when unwrapping an optional` |
| `int v = try f();` | `int v = f()!;` | `'try' can only be used in if/while conditionals or defer` |
| `return NEG;` | `return NEG~;` | `You need to add a trailing '~'` |
| `int v = f();` | `f()!` / `?? 0` | `It is not possible to cast from 'int?' to 'int'.` |
| `f()!` in `main` | `f()!!` | `Did you intend to use '!!' instead?` |
| `f();` | `(void)f();` | `which is an optional and must be handled` |
| `void? r = g();` | `fault e = @catch(g());` | `The use of 'void?' as a variable type is not permitted` |
| `if (try a \|\| try b)` | separate ifs | `Expected ')'.` |
| `defer f()!;` | `defer (void)f();` | `Rethrows are not allowed inside of defers.` |
| `if (opt)` | `if (try opt)` / `@ok(opt)` | `The expression may not be an optional` |
| `fn int? main()` | handle inside main | `The return type of 'main' cannot be an optional.` |
| `fault E { A }` | `excuse A;` | `global variables need to start with lower case` |
| `enum E : fault` | `excuse { A, B, }` | `The enum type must be an integer type not 'fault'.` |
| `faultdef { A, B }` | `excuse { A, B, }` | `A constant name was expected here` |
| `Result<int, E>` | `int?` | `A type name was expected here.` |
