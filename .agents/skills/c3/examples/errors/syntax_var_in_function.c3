// Wrong habit (Go/Rust/JS/C++ auto): `var x = 1;` in a normal function. Write the type; var is for macros/lambdas.
// error: Defining a variable using 'var x = ...' is only allowed inside a macro
fn void f() { var x = 1; }
