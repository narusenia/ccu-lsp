// Expression semantics that differ from C.
// expect: bitand true
// expect: shift 5
// expect: zero-prefix 777 511
// expect: elvis 7
// expect: order 12
import std::io;

int trace;
fn int step(int d) { trace = trace * 10 + d; return d; }

fn void main()
{
	int a = 6;
	// & | ^ bind tighter than == : (a & 2) == 2. In C this is a & (2 == 2).
	io::printfn("bitand %s", a & 2 == 2);
	// << >> bind tighter than + - : 1 + (1 << 2). In C: (1 + 1) << 2 == 8.
	int one = 1;
	io::printfn("shift %d", one + 1 << 2);
	// A leading 0 is NOT octal: 0777 is decimal 777. Use 0o777.
	io::printfn("zero-prefix %d %d", 0777, 0o777);
	int zero = 0;
	io::printfn("elvis %d", zero ?: 7);   // a ?: b  ==  a ? a : b
	int sum = step(1) + step(2);          // operands evaluate left to right
	io::printfn("order %d", trace);
}
