// Wrong habit (C3 <= 0.7.8): `module foo {Type};`. Removed in 0.8.0.
// Correct: module foo <Type>;
// error: Expected ';'
module foo {Type};
struct Foo { Type a; }
