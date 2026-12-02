// bitstruct replaces C bitfields: explicit backing type and bit ranges.
// expect: flags 5
// expect: packed 35
import std::io;

bitstruct Flags : char
{
	bool visible;                 // bool-only form: one bit each, in order
	bool dirty;
	bool locked;
}

bitstruct Packed : ushort
{
	int lo : 0..3;                // inclusive bit range
	uint hi : 4..7;
}

fn void main()
{
	Flags f = { .visible, .locked = true };  // bare `.field` sets a bool to true
	io::printfn("flags %d", (char)f);        // cast to the backing type
	Packed p;
	p.lo = 3;
	p.hi = 2;
	io::printfn("packed %d", (ushort)p);
}
