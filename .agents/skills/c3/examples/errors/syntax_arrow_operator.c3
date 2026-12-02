// Wrong habit (C/C++): `p->field`. C3 uses `.` for pointers too.
// error: Expected ';'
struct Point { int x; }
fn void set(Point* p) { p->x = 1; }
