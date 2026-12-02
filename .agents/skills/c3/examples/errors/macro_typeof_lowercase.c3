// Wrong habit (GCC typeof / C3 <= 0.7 $typeof): use $Typeof(expr).
// error: 'typeof' could not be found
struct Foo { int a; }
fn void main() { Foo f; typeid t = typeof(f); }
