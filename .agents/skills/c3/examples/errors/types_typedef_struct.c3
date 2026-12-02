// Wrong habit (C): `typedef struct { ... } Foo;`. Write `struct Foo { ... }`.
// error: Names of distinct types must start with an uppercase letter.
typedef struct { int a; } Foo;
