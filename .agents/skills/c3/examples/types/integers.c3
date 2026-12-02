// Builtin integer/float types, sizes, literals and type properties (`Type::prop`).
// expect: sizes 1 1 2 4 8 16
// expect: limits 2147483647 -128 255
// expect: literals 1000000 255 10 15 3
// expect: chars A -1 255
// expect: floats 1.500000 2000.000000
import std::io;

fn void main()
{
	// ichar/char = 8, short/ushort = 16, int/uint = 32, long/ulong = 64, int128/uint128 = 128.
	// `char` is UNSIGNED; `ichar` is the signed byte. sz/usz/iptr/uptr are pointer-sized.
	io::printfn("sizes %d %d %d %d %d %d", char::size, ichar::size, short::size,
		int::size, long::size, int128::size);
	io::printfn("limits %d %d %d", int::max, ichar::min, char::max);
	int dec = 1_000_000;          // `_` separators
	int hex = 0xFF;
	int bin = 0b1010;
	int oct = 0o17;               // octal needs 0o
	uint u = 3u;                  // suffixes: u l ul ll ull; f for float
	long l = 10l;
	ulong ul = 5ul;
	io::printfn("literals %d %d %d %d %d", dec, hex, bin, oct, u);
	char c = 'A';
	io::printfn("chars %c %d %d", c, (ichar)-1, (char)255);
	float f = 1.5f;
	double d = 2e3;               // float literals default to double
	io::printfn("floats %f %f", f, d);
}
