# C3 types: builtins, literals, conversions, structs, enums, arrays, strings, pointers, typedef/alias, any

Verified with c3c 0.8.6. Every code block is backed by a passing file under `examples/`.
Error messages quoted below are real c3c 0.8.6 output (see `examples/errors/types_*.c3`).

## Builtin types

| Signed | Unsigned | Bits |
|---|---|---|
| `ichar` | `char` | 8 |
| `short` | `ushort` | 16 |
| `int` | `uint` | 32 |
| `long` | `ulong` | 64 |
| `int128` | `uint128` | 128 |
| `sz` | `usz` | pointer diff / size (64 on 64-bit targets) |
| `iptr` | `uptr` | pointer-sized |

- `char` is **unsigned**. The signed byte is `ichar`.
- Sizes are fixed. There is no `long long`, `unsigned int`, `int32_t`, `size_t`, `u8`, `i32` or `usize`.
  These give `Expected a type here.` or a parse error.
- Floats: `float` (32 bits) and `double` (64 bits), plus `float16`, `bfloat` and `float128`. `bool` uses `true`/`false`.
- `sz` (signed) is the default size type since 0.8.0:
  - `.len` returns `sz`.
  - Older code and docs use `usz`/`isz`. `isz` was renamed to `sz`.
- Type properties use `::`. Write `int::max`, `ichar::min`, `Foo::size`, `int::typeid` and `Color::values`.
  `int.max` gives `'int' does not have a member or method 'max'.` There is no `sizeof(x)` function.
- Printing: `%d` works for every integer width. `%u`, `%lu` and `%lld` are compile errors.
  `%s` prints anything, including enums, arrays and vectors.

```c3
io::printfn("sizes %d %d %d %d %d %d", char::size, ichar::size, short::size,
	int::size, long::size, int128::size);          // 1 1 2 4 8 16
io::printfn("limits %d %d %d", int::max, ichar::min, char::max);
```
`examples/types/integers.c3`

## Literals

- Integer bases: `1_000_000`, `0xFF`, `0b1010` and `0o17` (octal).
  `017` is **decimal** 17 in c3c 0.8.6 (see syntax.md).
- Suffixes: `u`, `l`, `ul`, `ll`, `ull` for integers, `f` for float.
  - A float literal without a suffix is a `double`.
  - Rust/Zig suffixes such as `1i32` give `This doesn't seem to be a valid literal.`
- An unsuffixed decimal is an `int` if it fits, otherwise the smallest signed type that holds it.
  `int x = 3_000_000_000;` is an error (`out of range for 'int'`).
- Negative values never convert implicitly to unsigned types:
  - `ulong x = -1;` gives `The value '-1' is out of range for 'ulong', so an explicit cast is needed.` Use `ulong::max`.
  - `-3u` is an error. Write `-(3u)`.
- Character literals: `'A'`. Multi-char literals `'ab'`, `'TEST'` and `'FOOBARXX'` become `ushort`, `uint` and `ulong`.
- Strings: `"..."` with escapes, `` `raw` `` without escapes (double a backtick to embed one).
  `x"48 65"` (hex) and `b64"..."` produce byte arrays.
- The null pointer is `null`. `NULL`, `nullptr` and `nil` do not exist.
  `NULL` gives a confusing `Did you mean the fault 'NULL' in module std::collections::ref?`

```c3
int oct = 0o17;
uint u = 3u;
long l = 10l;
float f = 1.5f;
double d = 2e3;
```
`examples/types/integers.c3`

## Conversions: implicit vs explicit `(Type)`

**Implicit (no cast):**
- Widening a *simple* expression (a variable or a literal): `long x = some_int;`, `double d = some_int;`.
- A literal that fits the target type: `char c = 65;`, `float f = 1.0;`.
- Any pointer to `void*` and `void*` to any pointer.
- `int[N]*` to `int*` or to the slice `int[]`. A slice to a pointer of its element.
- A struct with an `inline` member to that member's type (or a pointer to it).
- A `typedef X = inline T` to `T`, and `String` to `char[]` / `char*`.
- Any value in a condition: `if (i)`, `if (ptr)`, `if (d)`.

**Needs a cast (each case is a compile error without one):**
- Widening an arithmetic result. Both of these fail:
  - `long g = a + b;` gives `... because the widening of the expression may be done in more than one way.`
  - `double d = i + 2;` fails the same way.

  Cast one operand instead: `(long)a + b`.
- Any narrowing, int or float: `char c = i;` gives `'int' cannot implicitly be narrowed to 'char', but you may use a cast.`
  - Exception: `.len` (which is `sz`) may narrow to `int`, so `int n = s.len;` compiles.
- Signed to unsigned of the same width (`int` to `uint`, `sz` to `usz`), including arrays, slices and vectors (`int[3]` to `uint[3]`, new in 0.8.6).
  A smaller unsigned type still widens into a larger signed one (`uint` to `sz`).
- Float to int: `(int)d` truncates. A constant that does not fit, such as `(int)1e30`, is an error.
- Int to bool: `bool b = 1;` is an error. Write `x != 0` or `(bool)x`. Bool to int also needs a cast.
- Between unrelated pointer types: `int* i = point_ptr;` is an error.
- Between enums and integers, typedefs and their base type, and String and ZString (all covered below).

```c3
long one = a;                  // ok: plain variable widens
long sum = (long)a + b;        // arithmetic: cast an operand
int trunc = (int)d;            // float -> int
uint ui = (uint)a;             // signed -> unsigned
bool flag = a != 0;
```
`examples/types/conversions.c3`

## Structs and unions

- Declare with `struct Point { int x; int y; }`.
  - No trailing `;` (`';' wasn't expected here, try removing it.`).
  - No `typedef struct {...} Foo;`.
  - Use the type as `Point p;`, never `struct Point p;`.
- Initializers:
  - positional `{ 1, 2 }` or designated `{ .y = 5 }` (omitted fields are zeroed)
  - nested `{ .pos.x = 1 }`
  - splat-then-override `{ ...p, .y = 9 }`
  - compound literal `(Point){ 3, 4 }`, or just `{ 3, 4 }` when the type is inferred (returns, arguments)
- Assigning the same member twice in one initializer is an error (0.8.6).
- Nested named struct: `struct pos { int x; }` inside the body, with the member name after `struct`.
  The C form `struct { int x; } pos;` is an error. Anonymous `union { ... }` members are accessed directly.
- `inline Base base;` creates a subtype: `Derived*` passes where `Base*` is expected, and `d.id` reaches into `base`.
- Member access is always `.`, also through pointers (`n.next.v`). `->` does not exist.
  c3c 0.8.6 even auto-dereferences `Foo**` for `.` (the docs say only one level), but do not rely on it.
- Structs do not support `==` (`'Point' does not support comparisons.`). Arrays and slices do.
- Structs cannot hold C bitfields (`int a : 3;`). Use a bitstruct.

```c3
struct Shape
{
	int kind;
	struct pos { int x; int y; }   // named nested struct
	union { int radius; float side; }
}
struct Derived { inline Base base; int extra; }
Point r = { ...p, .y = 9 };
```
`examples/types/structs.c3`

## Bitstructs

- `bitstruct Name : backing_type { int a : 0..3; uint b : 4..7; }`. Bit ranges are inclusive. A single bit is written `bool f : 7;`.
- For an all-bool bitstruct, leave out the ranges: each field takes one bit, in order.
- In an initializer, `.flag` alone sets that bool to true.
- Cast to the backing type to get the raw bits: `(char)f`.
- You cannot take the address of a bitstruct member.

```c3
bitstruct Flags : char { bool visible; bool dirty; bool locked; }
Flags f = { .visible, .locked = true };   // (char)f == 5
```
`examples/types/bitstructs.c3`

## Enums and constsets

- An `enum` has ordinals 0..n-1 with no gaps. Values cannot be assigned:
  `enum Color { RED = 1 }` gives `Expected '}'.` Use `constset` for C-style explicit values.
- Write the value as `Color.RED`, or just `RED` when the type is inferred (assignment, argument, `case`).
  `Color::RED` is an error, because `::` is for type properties.
- Associated values: `enum Planet : (String label, double mass) { EARTH { "Earth", 5.97e24 } }`, then `p.label`.
  An optional backing type goes before the parens: `enum State : int (String label)`.
- Properties:
  - `e.ordinal`, and `e.description` for the name (`.nameof` was removed in 0.8.0).
  - `Color::from_ordinal(n)`, `Color::values`, `Color::names` and `Color::len`.
- Conversions are explicit both ways: `(int)e` or `e.ordinal`, and `(Color)n`.
  - `int i = e;` gives `It is not possible to implicitly cast the enum 'Color' to 'int' ...`
- Arithmetic:
  - `e + 1` gives `Cannot do the addition 'Color' + 'int'.`
  - `e++` and `e--` are allowed and wrap around (BLUE++ becomes RED).
- An enum value indexes an array directly: `counts[Color.BLUE]`.
- `enum E : inline int` was removed in 0.8.0.
- `constset Key : int { ESC = 27, SPACE = 32, BANG }` gives C-enum-like named constants (BANG = 33).
  - Casts are required unless it is declared `: inline T`.
  - Older code and docs call it `constdef`, which still compiles.

```c3
enum Color { RED, GREEN, BLUE }
enum Planet : (String label, double mass)
{
	MERCURY { "Mercury", 3.3e23 },
	EARTH   { "Earth",   5.97e24 },
}
constset Key : int { ESC = 27, SPACE = 32, BANG }
```
`examples/types/enums.c3`

## Arrays, slices, vectors

- Fixed array: `int[3] a`. The size goes on the type.
  - `int a[3]` gives `... In C3, you need to use something like 'int[4] x' instead.`
  - `int[*] a = {...}` infers the length.
- Arrays are values: assignment and parameter passing **copy** them.
  - Arrays never decay to pointers: `int* p = a;` gives `You cannot cast 'int[3]' to 'int*'.` Use `&a`.
- Multi-dimensional arrays read right to left.
  `int[2][3] m` is 3 elements of `int[2]`, so the valid indices are `m[0..2][0..1]`. C's `int m[2][3]` is C3 `int[3][2]`.
- `int[3]* p`: `p[1]` indexes whole `int[3]`s. Write `(*p)[1]` or `p.[1]`.
- A slice `int[]` is a pointer plus a `sz len`:
  - From an array: `int[] s = &arr;`. Literals work too: `int[] s = { 1, 2, 3 };`.
  - Ranges: `a[1..3]` has an **inclusive** end, `a[1:3]` is start and length.
  - `^n` means `len - n`: `a[^1]` is the last element, `a[^2..]` the last two.
- Equality with `==` works for arrays and slices (element-wise), including `String == "lit"`.
- Vectors `int[<3>]` support element-wise math and swizzles (`.x`, `.xy`, `{ .xy = 1 }`).
  Elements must be ints, floats, bools, pointers or enums. `Point[<2>]` is an error.

```c3
int[2][3] grid;          // 3 rows of int[2]
grid[2][1] = 3;
int[] s1 = five[1..3];   // {2,3,4}: inclusive end
int[] s2 = five[1:3];    // {2,3,4}: start:len
io::printfn("%d %d", (*pa)[1], pa.[2]);
```
`examples/types/arrays_slices.c3`, `examples/types/vectors.c3`

## Strings

- `String` is `typedef String = inline char[]`, a slice that is not NUL-terminated. Use it by default.
  It has `.len`, slicing and `==`.
- `ZString` is `typedef ZString = inline char*`, a NUL-terminated string for C APIs.
- Literals convert to `String`, `ZString`, `char*`, and `char[]`/`char[N]` arrays.
- `String` to `char*` is implicit (through `inline char[]`).
- `String` to `ZString` needs `(ZString)s`, and you must make sure the data is NUL-terminated.
- `ZString` to `String`: call `z.str_view()`. A cast or plain assignment is an error.
- Literals are read-only. Writing through `String s = "abc"` is UB. Use `char[4] buf = "abc";` for a mutable copy.
- `+` does not concatenate. Allocating string helpers are covered in `memory-allocators.md`.

```c3
String s = "hello";
ZString z = "zed";
String view = z.str_view();
ZString back = (ZString)"lit";
char[4] buf = "abc";
```
`examples/types/strings.c3`

## Pointers

- Pointer types: `int*`, `Foo**`, and `void*` (a wildcard that converts implicitly in both directions).
- Pointer arithmetic and `p[i]` work as in C.
- `&&expr` gives the address of a temporary. It stays valid until the end of the function.
- There is no `->` and no pointer decay of arrays.

```c3
Point* p = &pt;
io::printfn("field %d", p.x);
void* v = p;
Point* back = v;
int* none = null;
int t = read(&&7);
```
`examples/types/pointers.c3`

## alias vs typedef (C's typedef is `alias`)

- `alias Name = Type;` gives the same type another name, so it converts freely.
  `alias` also names functions, globals and modules (`alias bb = module std::...;`).
- `typedef Name = Type;` creates a **new distinct type**:
  - No implicit conversion either way, not even from literals.
  - `UserId id = 0;` gives `Implicitly casting 'int' to 'UserId' is not permitted`.
  - Arithmetic between values of the same typedef (`a + 1`) still works.
- `typedef Meters @constinit = int;` lets literals convert implicitly (the 0.8.0 default flip).
  Docs (`alias.md`) still show `typedef Foo = int; Foo f = 0;` as valid. c3c 0.8.6 rejects that unless `@constinit` is present.
- `typedef Handle = inline int;` converts implicitly *to* `int` but not from it.
- C `typedef int X;` gives `Names of distinct types must start with an uppercase letter.`
  `distinct` (0.8.3 experiment) and `def` (≤0.6) no longer exist.
- Function pointers: `alias Callback = fn void(int);`, assigned with `&function`.

```c3
alias Score = int;
alias Callback = fn void(int);
typedef UserId = int;
typedef Meters @constinit = int;
typedef Handle = inline int;
```
`examples/types/typedef_alias.c3`

## any

- `any` is a typeid plus a pointer. Build it from a **pointer**: `describe(&x)`.
  `g(3)` gives `You cannot cast 'int' to 'any'.` Use `&&3` for a temporary.
- Use `a.type` (a typeid) and `a.ptr`. You can `switch (a.type) { case int: ... }` on it.
- Get a typed pointer with `(int*)a` after checking the type, or with `anycast(a, int)`, which returns an Optional.
- `args...` varargs arrive as `any[]`. Interfaces are covered in `generics.md`.

```c3
fn void describe(any a)
{
	switch (a.type)
	{
		case int:    io::printfn("int %d", *(int*)a);
		case String: io::printfn("str %s", *(String*)a);
		default:     io::printn("other");
	}
}
```
`examples/types/any_type.c3`
