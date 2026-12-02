// interface + @dynamic, optional methods, any with typeid checks.
// expect: square 4.0
// expect: ? 3.0
// expect: square case
// expect: to ok 2.0
// expect: anycast failed
// expect: 4.0 2.0
import std::io;

interface Shape
{
	fn double area();                 // no self parameter here
	fn String name() @optional;
}
struct Square (Shape) { double side; }          // implements Shape
fn double Square.area(&self) @dynamic => self.side * self.side;
fn String Square.name(&self) @dynamic => "square";
struct Circle (Shape) { double r; }
fn double Circle.area(&self) @dynamic => 3.0 * self.r * self.r;

fn void describe(Shape s)
{
	String n = "?";
	if (&s.name) n = s.name();        // test an @optional method first
	io::printfn("%s %.1f", n, s.area());
}

fn void main()
{
	Square sq = { 2 };
	Circle c = { 1 };
	describe(&sq);                    // pass a pointer, not a value
	describe(&c);

	any a = &sq;                      // any = pointer + typeid
	switch (a.type)
	{
		case Circle: io::printn("circle case");
		case Square: io::printn("square case");
		default: io::printn("other");
	}
	if (try v = a.to(Square)) io::printfn("to ok %.1f", v.side);
	Square* sp = (Square*)a;          // unchecked cast
	int i = 5;
	any ai = &i;
	if (catch anycast(ai, double)) io::printn("anycast failed");
	Shape s2 = (Shape)a;              // explicit any -> interface
	io::printfn("%.1f %.1f", s2.area(), sp.side);
}
