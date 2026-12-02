// Wrong habit (C++ Base*): pointer-to-interface. The interface type itself is already a fat pointer.
// Correct: Shape s = &sq;
// error: Implicitly casting 'Square*' to 'Shape*' is not permitted
interface Shape { fn double area(); }
struct Square (Shape) { double side; }
fn double Square.area(&self) @dynamic => self.side;
fn void main() { Square sq; Shape* s = &sq; }
