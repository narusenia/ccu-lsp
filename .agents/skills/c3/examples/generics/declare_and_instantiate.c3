// Generic struct, generic function, alias of an instance, stdlib List{int}.
// expect: 3 3.500000
// expect: 9 16
// expect: [5, 6]
// expect: 4
import std::io;
import std::collections::list;

struct Pair <Type>                  // parameters go AFTER the name, in < >
{
	Type a, b;
}
fn Type Pair.sum(self) => self.a + self.b;

fn Type square(Type t) <Type> => t * t;   // < > after the parameter list

struct Ring <Type, LEN>             // constant parameter: UPPER_CASE name
{
	Type[LEN] data;
}

alias IntPair = Pair{int};          // instantiate with { }
alias isquare = square{int};

fn void main()
{
	IntPair p = { 1, 2 };
	Pair{double} q = { 1.5, 2.0 };
	io::printfn("%d %s", p.sum(), q.sum());
	io::printfn("%d %d", isquare(3), square{long}(4));
	List{int} l;
	l.push(5);
	l.push(6);
	io::printfn("%s", l);
	l.free();
	Ring{int, 4} r;
	io::printn(r.data.len);
}
