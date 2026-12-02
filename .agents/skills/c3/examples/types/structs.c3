// Structs, unions, nested members, initializers, `inline` subtyping, `.` through pointers.
// expect: p 1 2
// expect: q 0 5
// expect: r 1 9
// expect: nested 1 3
// expect: base 7 7
// expect: list 2
import std::io;

struct Point { int x; int y; }    // no trailing `;`, no `typedef struct`

struct Shape
{
	int kind;
	struct pos { int x; int y; }  // named nested struct: name AFTER `struct`
	union                          // anonymous union: members accessed directly
	{
		int radius;
		float side;
	}
}

struct Base { int id; }
struct Derived
{
	inline Base base;              // Derived converts to Base / Base*
	int extra;
}

struct Node { int v; Node* next; }

fn int base_id(Base* b) => b.id;

fn void main()
{
	Point p = { 1, 2 };
	Point q = { .y = 5 };          // omitted fields are zeroed
	Point r = { ...p, .y = 9 };    // splat then override
	io::printfn("p %d %d", p.x, p.y);
	io::printfn("q %d %d", q.x, q.y);
	io::printfn("r %d %d", r.x, r.y);
	Shape s = { .pos.x = 1, .radius = 3 };
	io::printfn("nested %d %d", s.pos.x, s.radius);
	Derived d = { .base.id = 7 };
	io::printfn("base %d %d", base_id(&d), d.id);  // inline member fields are reachable
	Node second = { 2, null };
	Node first = { 1, &second };
	Node* n = &first;
	io::printfn("list %d", n.next.v);              // `.` works through pointers; no `->`
	Point t = (Point){ 3, 4 };                     // compound literal (type usually inferred)
}
