// Fixed arrays (values), slices (ptr+len views), ranges, pointer-to-array, multi-dim order.
// expect: copy [1, 2, 3] [9, 2, 3]
// expect: inferred 2
// expect: ranges [2, 3, 4] [2, 3, 4] 5 [4, 5]
// expect: ptr 2 3
// expect: grid 3
// expect: sum 15
import std::io;

fn int total(int[] xs)
{
	int t;
	foreach (x : xs) t += x;
	return t;
}

fn void main()
{
	int[3] a = { 1, 2, 3 };       // size goes on the type: int[3] a, not int a[3]
	int[3] b = a;                 // arrays copy by value
	b[0] = 9;
	io::printfn("copy %s %s", a, b);
	int[*] inferred = { 4, 5 };   // [*] infers the length (C: int x[] = ...)
	io::printfn("inferred %d", inferred.len);
	int[5] five = { 1, 2, 3, 4, 5 };
	int[] s1 = five[1..3];        // start..end, end INCLUSIVE
	int[] s2 = five[1:3];         // start:length
	io::printfn("ranges %s %s %d %s", s1, s2, five[^1], five[^2..]);  // ^n = len - n
	int[3]* pa = &a;
	int* first = pa;              // int[3]* -> int* implicit (no decay of the array itself)
	io::printfn("ptr %d %d", (*pa)[1], pa.[2]);   // pa[1] would index whole int[3]s
	int[2][3] grid;               // THREE rows of int[2]: dims read right-to-left vs C
	grid[2][1] = 3;
	io::printfn("grid %d", grid[2][1]);
	io::printfn("sum %d", total(&five));          // &array -> slice
	int* raw = s1;                // slice -> pointer: implicit
}
