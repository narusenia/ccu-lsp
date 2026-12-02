// `any`: a typeid + pointer. Build from a POINTER, switch on `.type`.
// expect: int 4
// expect: str hi
// expect: other
import std::io;

fn void describe(any a)
{
	switch (a.type)
	{
		case int:    io::printfn("int %d", *(int*)a);
		case String: io::printfn("str %s", *(String*)a);
		default:     io::printn("other");
	}
}

fn void main()
{
	int x = 4;
	String s = "hi";
	double d;
	describe(&x);                  // pass &x, not x
	describe(&s);
	describe(&d);
	any temp = &&42;               // && takes the address of a temporary
}
