// Functions: `fn`, default + named args, `=>` short bodies, typed varargs, splat, fn pointers.
// expect: area 6 12 20
// expect: sum 6 9
// expect: scaled 7
// expect: twice 8
import std::io;

fn int area(int w, int h = 2) => w * h;          // short body: `=> expr;`

fn int sum(int... xs)                             // typed vaarg: xs is int[]
{
	int total;                                    // zero-initialized
	foreach (x : xs) total += x;
	return total;
}

fn int scale(int x, int... rest, int factor = 1) => x * factor;

alias IntFn = fn int(int);                        // fn pointer types must be aliased
fn int dbl(int x) => x * 2;

fn void main()
{
	io::printfn("area %d %d %d", area(3), area(3, 4), area(w: 4, h: 5));   // named args: in declaration order
	int[2] arr = { 4, 5 };
	io::printfn("sum %d %d", sum(1, 2, 3), sum(...arr));   // `...` splats an array/slice
	io::printfn("scaled %d", scale(7, factor: 1));         // param after vaargs: named only
	IntFn f = &dbl;                                        // `&` required to take a fn pointer
	io::printfn("twice %d", f(4));
}
