// Declaring `struct X (Iface)` without implementing every non-@optional method.
// error: 'Shape' was not fully implemented, the required method 'area' needs to be implemented
interface Shape { fn double area(); }
struct Square (Shape) { double side; }
