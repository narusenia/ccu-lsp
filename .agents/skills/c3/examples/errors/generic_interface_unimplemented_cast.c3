// A type that does not declare the interface does not convert implicitly.
// error: 'double*' cannot be implicitly cast to 'Shape', but you can use an explicit cast
interface Shape { fn double area(); }
fn void main() { double d; Shape s = &d; }
