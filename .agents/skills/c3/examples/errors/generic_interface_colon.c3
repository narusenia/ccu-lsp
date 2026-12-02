// Wrong habit (C++/C#/Swift): `struct Square : Shape`. Interfaces go in parentheses.
// Correct: struct Square (Shape) { double side; }
// error: Expected '{'.
interface Shape { fn double area(); }
struct Square : Shape { double side; }
