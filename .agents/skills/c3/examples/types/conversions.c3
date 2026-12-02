// Implicit vs explicit conversions.
// expect: widen 7 7
// expect: casts 3 200 3.900000
// expect: mixed 3 5
// expect: len 3 3
// expect: bool true
import std::io;

fn void main()
{
	int a = 3;
	int b = 4;
	long one = a;                  // widening a plain variable: implicit
	long sum = (long)a + b;        // widening an arithmetic result: cast an operand
	io::printfn("widen %d %d", one + b, sum);
	double d = 3.9;
	int trunc = (int)d;            // float -> int: always a cast (truncates)
	char small = (char)200;        // narrowing: cast
	float f = (float)d;            // double -> float: cast
	io::printfn("casts %d %d %f", trunc, small, d);
	double mixed = a;              // int -> float of a plain variable: implicit
	double expr = (double)a + 2;   // `double x = a + 2;` is an error (ambiguous widening)
	io::printfn("mixed %d %d", (int)mixed, (int)expr);
	int[] s = { 1, 2, 3 };
	sz n = s.len;                  // .len is `sz` (signed), not usz
	int as_int = (int)s.len;       // cast when narrowing a non-.len sz value
	io::printfn("len %d %d", n, as_int);
	uint ui = (uint)a;             // signed <-> unsigned of the same width: cast
	bool flag = a != 0;            // int -> bool: compare (or cast); `if (a)` is fine
	io::printfn("bool %s", flag);
}
