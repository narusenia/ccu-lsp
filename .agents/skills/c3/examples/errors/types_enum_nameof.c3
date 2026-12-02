// Wrong habit (0.7 code): `.nameof` on an enum value. 0.8 uses `.description`.
// error: There is no field or method 'Color.nameof'.
enum Color { RED }
fn void f() { String s = Color.RED.nameof; }
