// Wrong habit (C): implicit conversions between unrelated pointer types. Cast (only void* is implicit).
// error: Implicitly casting 'Point*' to 'int*' is not permitted
struct Point { int x; }
fn void f(Point* p) { int* i = p; }
