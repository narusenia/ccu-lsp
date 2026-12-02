// Wrong habit (GLSL/Rust SIMD libs): vectors of structs. Vector elements: ints, floats, bools, pointers, enums.
// error: You cannot form a vector with elements of type 'Point'.
struct Point { int x; }
fn void f() { Point[<2>] v; }
