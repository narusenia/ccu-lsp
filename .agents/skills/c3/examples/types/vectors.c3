// SIMD vectors: Type[<N>], element-wise ops, swizzles.
// expect: vec [<3, 5, 7>] 3 [<3, 5>]
// expect: fill [<1.000000, 1.000000, 2.000000, 2.000000>]
import std::io;

fn void main()
{
	int[<3>] a = { 1, 2, 3 };
	int[<3>] b = a * 2 + 1;       // element-wise arithmetic, scalars broadcast
	io::printfn("vec %s %d %s", b, b.x, b.xy);
	float[<4>] v = { .xy = 1, .zw = 2 };   // swizzle designators
	io::printfn("fill %s", v);
}
