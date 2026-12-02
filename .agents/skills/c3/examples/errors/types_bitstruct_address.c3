// Wrong habit: taking the address of a bitstruct field.
// error: You cannot take the address of a bitstruct member.
bitstruct Packed : ushort { int lo : 0..3; }
fn void f() { Packed p; int* x = &p.lo; }
