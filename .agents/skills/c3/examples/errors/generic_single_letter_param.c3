// Wrong habit (C++/Rust/Java): name the type parameter T. All-caps names are constants in C3,
// so <T> declares a CONSTANT parameter. Use a PascalCase name with a lowercase letter.
// Correct: struct Box <Type> { Type v; }
// error: A type name was expected here.
struct Box <T> { T v; }
