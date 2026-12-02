// if/else, switch (implicit break, nextcase), loops, labels.
// expect: small
// expect: one-or-two
// expect: three then four
// expect: four
// expect: range 7
// expect: str B
// expect: cond positive
// expect: rev 2:30 1:20 0:10
// expect: doubled 20 40 60
// expect: pair 0 0
// expect: pair 1 0
// expect: done-block
import std::io;

fn void classify(int x)
{
	if (x < 0) return;                    // no else: same-line single statement is ok
	if (x < 10)                           // with an else chain: { } on every branch
	{
		io::printn("small");
	}
	else if (x < 100)
	{
		io::printn("medium");
	}
	else
	{
		io::printn("large");
	}
}

fn void sw(int x)
{
	switch (x)
	{
		case 1:                 // empty case falls through
		case 2:
			io::printn("one-or-two");   // implicit break: no `break;` needed
		case 3:
			io::print("three then ");
			nextcase;           // explicit fallthrough to the next case
		case 4:
			io::printn("four");
		case 5..9:              // inclusive case range
			io::printfn("range %d", x);
		default:
			break;
	}
}

fn void main()
{
	classify(5);
	sw(1);
	sw(3);
	sw(7);
	String s = "b";
	switch (s)                  // switch works on strings
	{
		case "a": io::printn("str A");
		case "b": io::printn("str B");
		default: io::printn("str ?");
	}
	int v = 5;
	switch                      // no expression = switch (true): first true case wins
	{
		case v < 0: io::printn("cond negative");
		case v > 0: io::printn("cond positive");
		default: io::printn("cond zero");
	}
	int[3] arr = { 10, 20, 30 };
	io::print("rev");
	foreach_r (i, val : arr) io::printf(" %d:%d", i, val);  // reverse iteration
	io::printn();
	foreach (&ref : arr) *ref *= 2;                          // `&` gives a pointer
	io::printfn("doubled %d %d %d", arr[0], arr[1], arr[2]);
	for OUTER: (int i = 0; i < 3; i++)                       // label goes after the keyword
	{
		for (int j = 0; j < 3; j++)
		{
			if (j == 1) continue OUTER;
			if (i == 2) break OUTER;
			io::printfn("pair %d %d", i, j);
		}
	}
	do BLOCK:                   // do-without-while runs once; acts like a breakable block
	{
		if (v > 0) break BLOCK;
		io::printn("not printed");
	};
	io::printn("done-block");
	int n = 3;
	while (n > 0) n--;
	do { n++; } while (n < 2);
}
