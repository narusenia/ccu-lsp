// Variables, constants, zero-init, static locals.
// expect: zero 0 0
// expect: consts 3 hello
// expect: counter 1 2
// expect: pair 0 10
import std::io;

const LIMIT = 3;                 // untyped constant: UPPER_CASE required
const String GREETING = "hello"; // typed constant
int g_count;                     // globals: lower_case, zero-initialized

struct Point { int x; int y; }

fn int next_id()
{
	static int n;                // static local keeps its value between calls
	return ++n;
}

fn void main()
{
	int a;                       // locals are zeroed too (C leaves them garbage)
	Point p;                     // all fields zeroed
	int scratch @noinit;         // opt out of zero-init; must assign before reading
	scratch = 1;
	io::printfn("zero %d %d", a, p.y);
	io::printfn("consts %d %s", LIMIT, GREETING);
	io::printfn("counter %d %d", next_id(), next_id());
	int x;                       // one declaration per statement when initializing
	int y = 4;
	// Several loop variables: repeat the type for each one.
	for (int i = 0, int j = 10; i < 1; i++, j--) io::printfn("pair %d %d", i, j);
}
