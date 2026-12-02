// fn-like macros, @-macros with #expr, $const params, $Type params, vaargs.
// expect: 2 1 9 1 2
// expect: 12 55 6
// expect: a + b = 3
import std::io;

macro square(x) => x * x;                    // no # / @body: plain name
macro int @twice(#expr) { #expr; return #expr; }   // #expr re-evaluated each use
macro void @swap(#a, #b)
{
	var tmp = #a;
	#a = #b;
	#b = tmp;
}
macro sz size_plus($Type) => $Type::size + int::size;
macro long @fib(long $n)                     // $n must be compile-time constant
{
	$if $n <= 1:
		return $n;
	$else
		return @fib($n - 1) + @fib($n - 2);
	$endif
}
macro sum_all(...)                           // raw vaargs: $vaarg
{
	var $total = 0;
	$for var $i = 0; $i < $vaarg.len; $i++:
		$total += $vaarg[$i];
	$endfor
	return $total;
}
macro void @show(#expr) => io::printfn("%s = %s", $stringify(#expr), #expr)!!;

const long FIB10 = @fib(10);                 // folded at compile time

fn void main()
{
	int a = 1;
	int b = 2;
	@swap(a, b);
	int c = 0;
	int r = @twice(c++);
	io::printfn("%d %d %d %d %d", a, b, square(3), r, c);
	io::printfn("%d %d %d", size_plus(long), FIB10, sum_all(1, 2, 3));
	@show(a + b);
}
