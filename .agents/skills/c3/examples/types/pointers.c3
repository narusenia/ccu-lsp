// Pointers: `.` member access, void* wildcard, null, arithmetic, address of temporaries.
// expect: field 5
// expect: arith 20 30
// expect: null true
import std::io;

struct Point { int x; int y; }

fn int read(int* p) => *p;

fn void main()
{
	Point pt = { 5, 6 };
	Point* p = &pt;
	io::printfn("field %d", p.x);  // never `p->x`
	void* v = p;                   // anything -> void*: implicit
	Point* back = v;               // void* -> anything: implicit
	int* xp = (int*)p;             // other pointer conversions: cast
	int[3] arr = { 10, 20, 30 };
	int* ip = &arr[0];
	io::printfn("arith %d %d", *(ip + 1), ip[2]);
	int* none = null;              // `null`, not NULL / nullptr / nil
	io::printfn("null %s", none == null);
	int t = read(&&7);             // `&&` for temporaries; `&7` is an error
}
