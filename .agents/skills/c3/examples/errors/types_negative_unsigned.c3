// Wrong habit (C): `ulong x = -1;` for all-bits-set. Use ulong::max or an explicit cast.
// error: The value '-1' is out of range for 'ulong', so an explicit cast is needed.
fn void f() { ulong x = -1; }
