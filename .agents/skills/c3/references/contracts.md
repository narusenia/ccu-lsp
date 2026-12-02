# Contracts, assert, unreachable

Scope: `<* ... *>` doc contracts (`@param`, `@return`, `@return?`, `@require`, `@ensure`, `@pure`), `assert`, `$assert`, `unreachable`.
Verified with c3c 0.8.6.

## Doc contract syntax

- Contracts live in a `<* ... *>` block directly before `fn`/`macro`. Free text first, then tags.
- Not `/** ... */`, `///` or `//`: those are plain comments and are silently ignored (no checks).
- One tag per line. `<* @param [out] p @ensure *p > 0 *>` → `Expected the end of the contract here.`
  (A block with a single tag may stay on one line: `<* @require x > 0 *>`.)
- Descriptions need a `:` (mandatory since 0.8.0): `@require x > 0 : "msg"`, `@param x : "doc"`.
  Without it → `Expected a ':' before the description.` (`@return "doc"` takes no colon.)

```c3
<*
 Integer percentage.

 @param part : "numerator"
 @param whole : "denominator, must be positive"
 @require whole > 0 : "whole must be positive"
 @require [part] part >= 0 && part <= whole
 @ensure return >= 0 && return <= 100
 @return "part as a percentage of whole"
*>
fn int percent(int part, int whole)
```
Backed by `examples/contracts/require_ensure.c3`.

## Tags

| Tag | Meaning | Checked? |
|---|---|---|
| `@param [mode] name : "doc"` | names must match the signature | yes: unknown name → `There is no parameter 'x'` |
| `@require cond, cond : "msg"` | precondition | compile time if constant, runtime in safe builds |
| `@require [p] cond` | precondition pinned to parameter `p` (0.8.4+) | same; error points at that argument |
| `@ensure cond` | postcondition; the result is named `return` | runtime in safe builds |
| `@return "doc"` | documents the result | no |
| `@return? F1, F2, other_fn!` | faults this function may return | documentation |
| `@pure` | must not read/write globals or call impure code | yes: `'@pure' functions may not access globals.` |
| `@deprecated "msg"` | warn on use | yes |

- Conditions must be `bool`: `@require x` on an `int` → `'int' cannot implicitly be converted to 'bool'`.
  Write `@require x != 0`.
- Postconditions use `return`, not `result` (Eiffel/Dafny habit) → `'result' could not be found`.
- Macros use the same contracts; `$defined(expr)` in `@require` checks that an argument supports an operation.

## Pointer parameter modes

| Mode | Read | Write | Error on violation |
|---|---|---|---|
| (none) | yes | yes | — |
| `[in]` | yes | no | `'in' parameters may not be assigned to.` |
| `[out]` | no | yes | `'out' parameters may not be read.` |
| `[inout]` | yes | yes | — |
| `[&in]`, `[&out]`, `[&inout]` | as above + non-null | | `You may not pass null to the '&' parameter.` |

Also `[own]`, `[drop]`, `[init]` (documentation/analysis hints). Passing an `[in]` pointer on to an `[out]`
parameter is also rejected. The compiler does not see through aliasing (`int* b = p; *b = 1;` slips through).

```c3
<*
 @param xs : "values to scan"
 @param [&out] s : "written only (never read), non-null"
 @require xs.len > 0
*>
fn void stats(int[] xs, Stats* s)
```
Backed by `examples/contracts/param_refs.c3`.

## Fault documentation and `@pure`

```c3
<*
 @return? DIV_BY_ZERO
 @pure
*>
fn int? safe_div(int a, int b)
```
Backed by `examples/contracts/optional_contract.c3`.

## When contracts are checked

- **Compile time**: a call with constant arguments that violates `@require` fails:
  `@require "x > 0" violated: 'x must be positive'.`
- **Safe builds** (`-O0`, `-O1`, default, or `--safe=yes`): `@require` and `@ensure` become runtime
  checks; failure panics with `ERROR: '@require "x > 0" violated: ...'` plus a backtrace.
- **Unsafe builds** (`-O2` and up, or `--safe=no`): no checks. A violated contract is undefined
  behaviour and the optimizer may assume it holds. Never rely on a contract for input validation of
  untrusted data; return an Optional instead.
- The same switch controls bounds and null-dereference checks.

## `assert`, `$assert`, `unreachable`

- `assert(cond)` / `assert(cond, "fmt %d", x)`: runtime check in safe builds, an optimizer assumption in unsafe builds.
- `$assert cond : "msg";` is the compile-time assert, usable at top level or in functions.
  Not C11 `static_assert(cond, msg)` and not `$assert(cond, "msg")` → `Expected ')'.`
- `unreachable()` / `unreachable("msg")` is a macro call. Bare `unreachable;` (Zig) →
  `Expected a macro followed by (...).` Panics in safe builds; UB in unsafe builds.
- `!!` on an empty Optional panics in all builds (see `errors-optionals.md`).

```c3
$assert SLOTS > 0 : "need at least one slot";

fn int sign(Dir d)
{
    switch (d)
    {
        case NORTH: return 1;
        case SOUTH: return -1;
    }
    unreachable("bad Dir");
}
```
Backed by `examples/contracts/assert_unreachable.c3`.

## Choosing the mechanism

- Caller bug (wrong argument): `@require`.
- Your own bug (broken invariant): `assert` / `@ensure` / `unreachable()`.
- Expected runtime failure (I/O, parse, lookup): return `T?` with a fault. Not a contract.

## Wrong-habit → compiler message (all in `examples/errors/contract_*.c3`)

| Wrong | Fix | c3c says |
|---|---|---|
| `pos(0)` with `@require x > 0` | pass a valid value | `@require "x > 0" violated` |
| `@ensure result >= 0` | `@ensure return >= 0` | `'result' could not be found` |
| write through `[in]` | `[inout]` or no mode | `'in' parameters may not be assigned to.` |
| read through `[out]` | `[inout]` | `'out' parameters may not be read.` |
| `@pure` touching a global | drop `@pure` | `'@pure' functions may not access globals.` |
| `null` to `[&in]` | pass a valid pointer | `You may not pass null to the '&' parameter.` |
| `$assert(c, "m")` | `$assert c : "m";` | `Expected ')'.` |
| `unreachable;` | `unreachable();` | `Expected a macro followed by (...).` |
| two tags on one line | one tag per line | `Expected the end of the contract here.` |
| stale `@param count` | match the signature | `There is no parameter 'count'` |
| `@require x` (int) | `@require x != 0` | `'int' cannot implicitly be converted to 'bool'` |
| `@require x > 0 "msg"` | `@require x > 0 : "msg"` | `Expected a ':' before the description.` |
