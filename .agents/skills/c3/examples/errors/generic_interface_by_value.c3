// Wrong habit (Go/Java): assign a value to an interface. Interfaces hold pointers.
// Correct: Shape s = &sq;
// error: You can only convert pointers to an interface like 'Shape'.
interface Shape { fn double area(); }
struct Square (Shape) { double side; }
fn double Square.area(&self) @dynamic => self.side;
fn void main() { Square sq; Shape s = sq; }
