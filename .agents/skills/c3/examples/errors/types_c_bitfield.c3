// Wrong habit (C): `int a : 3;` bitfields in a struct. Use a bitstruct with bit ranges.
// error: Expected ';'
struct Flags { int a : 3; }
