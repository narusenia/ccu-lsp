// expect: hello 3
import std::io;

fn int add(int a, int b) => a + b;

fn void main()
{
	io::printfn("hello %d", add(1, 2));
}
