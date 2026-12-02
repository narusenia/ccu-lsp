// Trailing body: `; @body(params)` in the macro, `; Type name` at the call.
// expect: 0 1 2
// expect: [0]=10 [1]=20 [2]=30
// expect: 6 -1 7
import std::io;

macro @repeat(int $n; @body(i))
{
	$for var $i = 0; $i < $n; $i++:
		@body($i);
	$endfor
}
macro @each(arr; @body(idx, val))
{
	for (sz i = 0; i < arr.len; i++) @body(i, arr[i]);
}

struct Counter { int n; }
macro Counter.bump(&self, int by = 1) { self.n += by; }   // macro method
macro @opt(a = ...)                                       // optional argument
{
	$if $defined(a):
		return a;
	$else
		return -1;
	$endif
}

fn void main()
{
	@repeat(3; int i) { io::printf("%d ", i); };          // note the ';' after }
	io::printn();
	int[3] arr = { 10, 20, 30 };
	@each(arr; sz i, int v) { io::printf("[%d]=%d ", i, v); };
	io::printn();
	Counter c;
	c.bump();
	c.bump(5);
	io::printfn("%d %d %d", c.n, @opt(), @opt(7));
}
