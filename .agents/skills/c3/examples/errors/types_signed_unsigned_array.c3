// Wrong habit: assigning int[3] to uint[3]. Element signedness changes need a cast.
// error: Implicitly casting 'int[3]' to 'uint[3]' is not permitted
fn void f() { int[3] a; uint[3] b = a; }
