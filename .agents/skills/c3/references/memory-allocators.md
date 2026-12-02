# Memory and allocators

Scope: heap/temp allocation, `Allocator`, `@pool`, `t`-prefixed helpers, arenas, leak checks, ownership.
Verified with c3c 0.8.6.

## Model

- Manual memory, like C. No GC, no RAII, no destructors, no borrow checker, no `new`/`delete` keywords.
- Allocation goes through an `Allocator` (an interface: `acquire`/`resize`/`release`).
- Two builtin allocator variables: `mem` (heap, current thread allocator) and `tmem` (current temp allocator).
- Heap memory: free it, usually with `defer free(x);` right after allocating.
- Temp memory: never free it; it is released when the enclosing `@pool` exits.

## Heap allocation (`mem`)

| Want | C3 0.8.6 | Not |
|---|---|---|
| One zeroed `T` | `mem::new(T)` / `mem::new(T, { .x = 1 })` | `new T()`, `Box::new` |
| One uninitialized `T` | `mem::alloc(T)` | |
| Zeroed array (slice) | `mem::new_array(T, n)` → `T[]` | `calloc(n, sizeof(T))` |
| Uninitialized array | `mem::alloc_array(T, n)` | |
| Raw bytes | `malloc(n)`, `calloc(n)`, `realloc(p, n)` | |
| Size of a type | `T::size` | `sizeof(T)`, `T.sizeof`, `$sizeof(T)` |
| Copy a value / slice | `@clone(v)`, `@clone_slice(s)` | |
| Release | `free(p)` (also takes a slice) | `delete p` |

`mem::new` returns `T*`, `mem::new_array` returns `T[]`.

```c3
Point* p = mem::new(Point, { .x = 1, .y = 2 });
defer free(p);
int[] xs = mem::new_array(int, 4);
defer free(xs);                      // free takes the slice directly
void* bytes = malloc(Point::size);
```
Backed by `examples/memory/heap_basics.c3`.

## Explicit allocator: `alloc::` and the stdlib convention

- Functions that allocate take `Allocator` as the **first** parameter. The caller chooses `mem`, `tmem`
  or any custom allocator, and owns the result.
- `alloc::new(a, T)`, `alloc::new_array(a, T, n)`, `alloc::malloc(a, n)`, `alloc::free(a, p)`, `alloc::clone(a, v)`.
- Free with the same allocator that allocated. Plain `free(p)` means "free through `mem`".
- Write your own allocating functions the same way: `fn int[] range(Allocator a, int n)`.

```c3
fn int[] range(Allocator a, int n)
{
    int[] r = alloc::new_array(a, int, n);
    foreach (i, &x : r) *x = (int)i;
    return r;
}
```
Backed by `examples/memory/allocator_param.c3`.

Docs (memory blog post) say `allocator::new(a, T)`; c3c 0.8.6 has no `allocator` module for this, it is `alloc::new(a, T)`.

## Strings

`String` is a `char[]` slice; there is no ownership in the type. Who frees depends on which allocator made it.

| Want | Heap (free it) | Temp (no free) |
|---|---|---|
| Format | `string::format(mem, "%d", x)` | `string::tformat("%d", x)` |
| Concatenate | `s.concat(mem, t)` | `s.tconcat(t)` |
| Copy | `s.copy(mem)` | `s.tcopy()` |
| Join | `string::join(mem, parts, ",")` | `string::tjoin(parts, ",")` |
| Free | `s.free(mem)` or `free(s)` | — |

- No `+` on strings → `Cannot do the addition 'String' + 'String'.`
- `string::format("...")` / `s.concat(t)` without an allocator → `You cannot cast 'String' to 'Allocator'.`
- `s.free()` without allocator → `This call expected a parameter of type 'Allocator'`.
- String literals are static; never free them.

```c3
String s = string::format(mem, "%s-%d", "id", h[2]);
defer s.free(mem);
String c = s.concat(mem, "!");
defer free(c);
```
Backed by `examples/memory/allocator_param.c3`.

## Temp allocator and `@pool`

- `@pool() { ... };` pushes a temp scope; everything allocated on `tmem` inside is released at the end.
  Note the trailing `;` (missing → `Expected ';'`).
- `t`-prefixed helpers use `tmem`: `mem::tnew(T)`, `mem::talloc(T)`, `mem::temp_array(T, n)`,
  `tmalloc(n)`, `@tclone(v)`, `string::tformat`, `s.tconcat`, `s.tcopy`, `list.tinit()`, `file::load_temp`.
- Since 0.8.0, new temp helpers take a `t` prefix rather than `temp_`: `json::tload` replaces `json::temp_load`
  (deprecated) and `path::tnew` replaces `path::temp`. `mem::temp_array` still exists in 0.8.6.
- Sizes and counts use `sz` (signed; `isz` was renamed to `sz` in 0.8.0), e.g. `alloc::new_array(a, T, sz n)`.
- `fn T f(...) => @pool() { ... }` wraps a whole function body.
- `main` gets an implicit pool, so `t` helpers work there without writing `@pool`.
- `@pool` is a statement, not an expression: `String q = @pool() { return ...; };` →
  `cannot implicitly be converted to 'void'`. A `return` inside the body returns from the enclosing function.
- Never let temp memory outlive its pool (return it, store it in a global, send to another thread).
  c3c 0.8.6 does **not** reject returning a `tconcat` result out of a `@pool`; it is a use-after-free.
  To keep a result, copy it with a non-temp allocator before the pool ends.

```c3
fn int total_len(String a, String b) => @pool()
{
    String joined = a.tconcat(b);
    String msg = string::tformat("<%s>", joined);
    return (int)msg.len;
}
```
Backed by `examples/memory/temp_pool.c3`.

Docs (memory.md) say the compiler "will try to detect using temporary data after free"; c3c 0.8.6 compiles and runs an escaped temp string without any diagnostic in a default (safe) build.

## Containers

- `List{T}`, `HashMap{K, V}`, `DString`: `init(allocator)` / `tinit()`, release with `.free()`.
- An un-initialized container lazily uses the **temp** allocator on first use. For heap-backed containers
  call `init(mem)` explicitly (or use the `ONHEAP` constant for globals) and `defer x.free();`.

```c3
List{int} heap_list;
heap_list.init(mem);
defer heap_list.free();
```
Backed by `examples/memory/containers.c3`.

## Arenas and scoped allocators

- `DynamicArenaAllocator`: growable arena. `init(backing, page_size)`, allocate through `&arena`,
  `reset()` to drop everything, `free()` to return pages to the backing allocator.
- Pass `&arena` (a pointer) where an `Allocator` is expected.
- `mem::@scoped(&arena) { ... };` makes the arena the current `mem` inside the block, so code that
  allocates via `mem` (or plain `mem::new`) uses it.
- Others in `std::core::mem::allocators`: `ArenaAllocator` (fixed buffer, `mark`/`reset`),
  `BackedArenaAllocator`, `OnStackAllocator`; `@stack_mem(N; Allocator a) { ... };` for stack-buffer allocation.

```c3
DynamicArenaAllocator arena;
arena.init(mem, 1024);
defer arena.free();
int[] xs = alloc::new_array(&arena, int, 100);
arena.reset();
```
Backed by `examples/memory/arena.c3`.

## Leak checks

- `@assert_leak() { ... };` swaps `mem` for a tracking allocator and aborts with a report if anything
  allocated inside is still live at the end. Active in safe builds (or with `-D MEMORY_ASSERTS`).
- `TrackingAllocator t; t.init(mem); defer t.free();` then allocate via `&t`. Query
  `t.allocated()`, `t.allocation_count()`, `t.has_leaks()`, `t.print_report()`.
- `mem::@report_heap_allocs_in_scope() { ... };` prints a report for the block.

```c3
@assert_leak()
{
    int* p = mem::new(int);
    free(p);                         // without this: "Memory leak detected" + abort
};
```
Backed by `examples/memory/leak_check.c3`.

## Ownership conventions

- A function that takes an `Allocator` returns memory the caller owns.
- A function with a `t` prefix returns temp memory: valid until the current `@pool` ends.
- A function that returns a slice of its input (e.g. `s[1..]`, `trim`) allocates nothing.
- Types with an allocating `init` have a `.free()`; call it exactly once.
- Transfer on success, clean up on failure: `defer catch free(x);` (see `errors-optionals.md`).

## Wrong-habit → compiler message (all in `examples/errors/memory_*.c3`)

| Wrong | Fix | c3c says |
|---|---|---|
| `new Foo()` | `mem::new(Foo)` | `Expected ';'` |
| `Foo p = mem::new(Foo);` | `Foo* p = ...` | `You cannot cast 'Foo*' to 'Foo'.` |
| `string::format("%d", 1)` | `string::format(mem, ...)` / `tformat` | `You cannot cast 'String' to 'Allocator'.` |
| `"a".concat("b")` | `"a".concat(mem, "b")` / `tconcat` | `You cannot cast 'String' to 'Allocator'.` |
| `"a" + "b"` | `tconcat` / `tformat` | `Cannot do the addition 'String' + 'String'.` |
| `sizeof(Foo)` | `Foo::size` | `'sizeof' could not be found` |
| `Foo.sizeof` | `Foo::size` | `No method or inner struct/union 'Foo.sizeof' found.` |
| `allocator::new(mem, Foo)` | `alloc::new(mem, Foo)` | `'new' could not be found, try importing the 'allocator' module.` |
| `s.free()` | `s.free(mem)` | `This call expected a parameter of type 'Allocator'` |
| `@pool() { ... }` (no `;`) | `@pool() { ... };` | `Expected ';'` |
| `x = @pool() { return v; };` | compute inside, copy out | `cannot implicitly be converted to 'void'` |
