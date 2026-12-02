# Generics, methods, interfaces, operator overloading

Scope: generic declarations and instantiation, methods, `interface`/`any`, `@operator`. Verified with c3c 0.8.6.

Examples: `examples/generics/`. Wrong-habit errors: `examples/errors/generic_*.c3`.

## What does not exist

- No `template <typename T>`, no `impl` blocks, no `trait`, no `where` clauses, no concepts.
- No instantiation with `<>`: `List<int>` is parsed as comparisons ("You need to add explicit parentheses to clarify precedence.").
- No function or method overloading ("would shadow a previous declaration" / "This method is already defined for ..."). Use distinct names, default arguments, or a macro.
- No implicit `this`, no methods declared inside a struct body, no UFCS for free functions.
- No compile-time interfaces. `interface` is runtime dispatch over `any`-style fat pointers. Compile-time constraints are `@require` contracts and `$defined`.

## Declaring generics

Rule: parameters are declared with `< >` **after the name** (or after the parameter list for functions). Instantiate with `{ }`.

```c3
struct Pair <Type>                  // parameters go AFTER the name, in < >
{
	Type a, b;
}
fn Type Pair.sum(self) => self.a + self.b;

fn Type square(Type t) <Type> => t * t;   // < > after the parameter list

struct Ring <Type, LEN>             // constant parameter: UPPER_CASE name
{
	Type[LEN] data;
}

alias IntPair = Pair{int};          // instantiate with { }
alias isquare = square{int};
```
File: `examples/generics/declare_and_instantiate.c3`

- Type parameters must be PascalCase with a lowercase letter: `Type`, `Elem`, `Key`. **Not `T`**: an all-caps name is a constant, so `<T>` declares a value parameter and `T v;` fails with "A type name was expected here." (`errors/generic_single_letter_param.c3`).
- Value parameters (int, bool, enum constants) must be UPPER_CASE: `LEN`. A PascalCase name given a value fails: "Expected a type, not a value, for parameter 'Len'."
- `module foo {Type};` (pre-0.7.9 syntax) was removed in 0.8.0. Use `module foo <Type>;`.
- Nothing generic exists at runtime: each instance is a separate type. `Foo{int}` does not convert to `Foo{double}`.

## Generic module sections and groups

`module name <Type>;` makes every declaration in that section generic over `Type`.

```c3
module stack <Type>;
struct Stack
{
	Type[8] items;
	int len;
}
fn void Stack.push(&self, Type v) { self.items[self.len++] = v; }
fn Type first_of(Stack* s) => s.items[0];

module app;
import std::io, stack;
```
File: `examples/generics/generic_module.c3`

- Calls to generic functions from another module need the module prefix: `stack::first_of{int}(&s)`. Without it: "Functions from other modules must be prefixed with the module name".
- Types do not need the prefix: `Stack{int} s;`.
- **Groups**: within one module, every generic declaration with the *same parameter names* belongs to one group. Instantiating one instantiates all, and `@require` contracts on types/constants are shared by the group. So two unrelated structs both using `<Type>` in the same module share each other's contracts (`errors/generic_shared_contract.c3`). Give unrelated generics different parameter names. Contracts on generic *functions/macros* are not shared.

## Instantiation and inference

- Explicit: `List{int}`, `HashMap{String, int}`, `square{long}(4)`, `stack::first_of{int}(p)`.
- Prefer `alias` for repeated instances: `alias Scores = HashMap{String, int};`.
- Nested instances in a normal function body fail: "Recursively generic type declarations are only allowed inside of macros." Go through aliases:

```c3
alias IntList = List{int};
alias Grid = List{IntList};          // nested instance: go through an alias
alias Scores = HashMap{String, int};
```
File: `examples/generics/inference.c3`

Inference: **never from call arguments**. `square(3)` fails: "'square' is a generic function, did you forget the parameters '{ ... }'?". The only inference is from the assigned-to type, when it is an instance of the same group (also through a pointer, since 0.8.0):

```c3
	Cell{int}* c = new_cell(5);         // inferred new_cell{int}
	Cell{int} d = make(7);              // inferred make{int}
```
File: `examples/generics/inference.c3`

- `int z = zero();` for `fn Type zero() <Type>` does not infer (int is not an instance).
- Inference copies the target's generic arguments; it does not unify. `Grid g = nested();` for `fn List{List{Type}} nested() <Type>` infers `Type = List{int}` and fails. Write `nested{int}()`.

## Constraints and conditional members

```c3
<* @require Type::kind == SIGNED_INT ||| Type::kind == UNSIGNED_INT : "Integer types only" *>
struct Counter <Type> { Type n; }

// Different parameter name => different group, so Counter's contract does not apply.
struct Cell <Elem>
{
	Elem v;
	long extra @if(Elem::kind == SIGNED_INT);   // present only for signed ints
}
```
File: `examples/generics/constraints.c3`

- A failing contract reports: "Parameter(s) would violate constraint: @require ... violated: '<message>'".
- `@if(...)` is the conditional-compilation attribute for generic declarations/members. On non-generic top-level declarations use `@feat` (see `macros.md`).
- Generic reflection (0.8.2+): `Foo{int}::is_generic(Foo)`, `::generic_qname`, `::generic_args`.

## Methods

Rule: a method is a top-level `fn` whose name is `Type.name`. The first parameter is the receiver.

```c3
struct Counter { int n; }
fn void Counter.inc(&self) { self.n++; }     // &self: non-null Counter*
fn int Counter.get(self) => self.n;          // self: by value
fn int int.twice(self) => self * 2;          // methods on builtin types work
fn String String.head(self) => self[:2];
```
File: `examples/generics/methods.c3`

- Receiver forms: `&self` (non-null pointer), `self` (by value), or explicit `Counter* self` (nullable) / `Counter self`. The name `self` is convention, not a keyword.
- Always access fields through the receiver: `self.n`. Not `this.n`, not bare `n`.
- Dot works on values and pointers alike; there is no `->`.
- Explicit call form uses `.`: `Counter.inc(&c)`. Not `Counter::inc(&c)`: `::` after a type means a type property ("'inc' is not a valid property for 'Counter'.").
- Methods work on builtins, enums, distinct types, slices: `fn int int.twice(self)`. Integer literals need parentheses: `(21).twice()` (`21.twice()` lexes as a float).
- A free function `fn void inc(Counter* c)` is not dot-callable ("There is no field or method 'Counter.inc'.").
- A method may not share a name with a field ("already has a field with the same name").
- Methods on a generic type see the parameters: `fn Type Foo.add(self, Type b)`. A method on one instance, `fn int Stack{int}.total(&self)`, does not.
- Macro methods: `macro Counter.bump(&self, int by = 1) { ... }` (see `macros.md`).

## Interfaces and `any`

`any` is a fat pointer: data pointer + `typeid`. An interface is an `any` restricted to types that implement it. Dispatch is at runtime.

```c3
interface Shape
{
	fn double area();                 // no self parameter here
	fn String name() @optional;
}
struct Square (Shape) { double side; }          // implements Shape
fn double Square.area(&self) @dynamic => self.side * self.side;
fn String Square.name(&self) @dynamic => "square";
```
File: `examples/generics/interfaces.c3`

- Interface methods omit the receiver. `fn double area(&self);` fails: "Only typed parameters are allowed for functions."
- Declare implementation with parentheses after the name: `struct Square (Shape, Printable)`. Not `struct Square : Shape`.
- Every implementing method must be `@dynamic` ("must be marked '@dynamic' as it matches the method 'area' in interface 'Shape'."). Missing methods: "'Shape' was not fully implemented".
- `@optional` interface methods may be missing. Test before calling: `if (&s.name) ...`.
- Assign a **pointer**: `Shape s = &sq;`. A value fails ("You can only convert pointers to an interface"). `Shape*` is wrong too: the interface is already a pointer.
- `@dynamic` also works on types that do not declare the interface (even `int`), but then only an explicit cast `(Shape)&i` converts (`examples/generics/dynamic_misc.c3`).

`any` usage:

```c3
	any a = &sq;                      // any = pointer + typeid
	switch (a.type)
	{
		case Circle: io::printn("circle case");
		case Square: io::printn("square case");
		default: io::printn("other");
	}
	if (try v = a.to(Square)) io::printfn("to ok %.1f", v.side);
	Square* sp = (Square*)a;          // unchecked cast
```
File: `examples/generics/interfaces.c3`

- `any a = i;` fails ("You cannot cast 'int' to 'any'."). `int x = a;` fails too.
- Checked access: `a.to(Type)` (value, optional with `TYPE_MISMATCH`), `anycast(a, Type)` (pointer, optional). Unchecked: `(Type*)a`, `a.as(Type)`.
- `a.type == Square::typeid`, `a.ptr`, runtime `a.type.size` (`examples/generics/dynamic_misc.c3`). `switch (a.type)` cases may omit `::typeid`.
- Not `dynamic_cast`, not `instanceof`, not `a.(type)` (Go).

## Operator overloading

Rule: a normal method plus `@operator(op)`. Only on user-defined types.

```c3
struct Vec2 { int x, y; }
fn Vec2 Vec2.add(self, Vec2 o) @operator(+) => { self.x + o.x, self.y + o.y };
fn Vec2 Vec2.neg(self) @operator(-) => { -self.x, -self.y };
fn Vec2 Vec2.scale(self, int k) @operator_s(*) => { self.x * k, self.y * k };
fn bool Vec2.eq(self, Vec2 o) @operator(==) => self.x == o.x && self.y == o.y;
fn bool Vec2.less(self, Vec2 o) @operator(<) => self.x < o.x;
```
File: `examples/generics/operators.c3`

- Not `fn Vec Vec.operator+(...)` (C++): "Expected '('.".
- `int`/builtins cannot be overloaded: "Only user-defined types may have overloads."
- Comparisons: overload `==` and `<` only; `!=`, `<=`, `>`, `>=` are derived. `@operator(!=)` was removed in 0.8.0 ("For comparisons, use '<' and '=='...").
- Structs have no default `==` ("'Vec' does not support comparisons.").
- `+=` etc. derive from `+`; overload `@operator(+=)` only to optimize.
- `@operator_s(op)`: symmetric (`Vec*int` and `int*Vec`). `@operator_r(op)`: reversed only. An overload for `Vec + Vec` does not accept `Vec + int`.
- Bitstructs may not overload `^ & |`.

Container operators:

```c3
struct Bag { int[4] v; }
fn int Bag.get(&self, sz i) @operator([]) => self.v[i];
fn int* Bag.ref(&self, sz i) @operator(&[]) => &self.v[i];
fn void Bag.set(&self, sz i, int x) @operator([]=) { self.v[i] = x; }
fn sz Bag.len(&self) @operator(len) => self.v.len;
```
File: `examples/generics/operators.c3`

- `[]` + `len` enable `foreach (i, v : bag)` and `bag[^1]`. `&[]` enables `foreach (&r : bag)` and `&bag[i]`.
- Index type may be anything (e.g. `String` for maps). Only one `[]` overload per type.
