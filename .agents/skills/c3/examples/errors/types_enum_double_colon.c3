// Wrong habit (C++/Rust): `Color::RED`. Enum values use `.` (`Color.RED`) or just RED.
// error: A type property, like 'name' or 'size' was expected after '::'
enum Color { RED }
fn void f() { Color c = Color::RED; }
