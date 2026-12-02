// alias = same type, new name. typedef = NEW distinct type. (C's typedef -> alias.)
// expect: alias 5
// expect: typedef 3 10
// expect: inline 8
import std::io;

alias Score = int;                 // interchangeable with int
alias Callback = fn void(int);     // function pointer type
typedef UserId = int;              // distinct: no implicit conversion either way
typedef Meters @constinit = int;   // @constinit: literals convert implicitly
typedef Handle = inline int;       // inline: converts TO int implicitly, not from

fn void print_alias(int v) { io::printfn("alias %d", v); }

fn void main()
{
	Score s = 5;
	Callback cb = &print_alias;
	cb(s);
	UserId id = (UserId)3;         // cast required, even for a literal
	Meters m = 10;
	io::printfn("typedef %d %d", (int)id, (int)m);
	Handle h = (Handle)8;
	int raw = h;                   // inline typedef -> base type: implicit
	io::printfn("inline %d", raw);
}
