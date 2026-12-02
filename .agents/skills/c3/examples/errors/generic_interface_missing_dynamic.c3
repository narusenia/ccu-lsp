// Wrong habit (Go/Java): implementing methods are matched implicitly. They need @dynamic.
// Correct: fn double Square.area(&self) @dynamic => ...;
// error: must be marked '@dynamic' as it matches the method 'area' in interface 'Shape'.
interface Shape { fn double area(); }
struct Square (Shape) { double side; }
fn double Square.area(&self) => self.side;
