// enum (ordinals 0..n-1, no gaps), associated values, properties; constset for C-style values.
// expect: color GREEN 1 GREEN
// expect: from RED
// expect: wrap RED
// expect: all 3 [RED, GREEN, BLUE]
// expect: planet Earth 1
// expect: index 5
// expect: key 32 33
import std::io;

enum Color { RED, GREEN, BLUE }

enum Planet : (String label, double mass)      // associated values
{
	MERCURY { "Mercury", 3.3e23 },
	EARTH   { "Earth",   5.97e24 },
}

constset Key : int                             // C-like named values with gaps
{
	ESC = 27,
	SPACE = 32,
	BANG,                                      // 33
}

fn void main()
{
	Color c = GREEN;                           // type inferred from the target
	io::printfn("color %s %d %s", c, c.ordinal, Color.GREEN.description);
	io::printfn("from %s", Color::from_ordinal(0));
	Color last = BLUE;
	last++;                                    // ++/-- wrap around; + and - are errors
	io::printfn("wrap %s", last);
	io::printfn("all %d %s", Color::len, Color::values);
	Planet p = EARTH;
	io::printfn("planet %s %d", p.label, p.ordinal);
	int[3] counts;
	counts[Color.BLUE] = 5;                    // enums index arrays directly
	io::printfn("index %d", counts[2]);
	Color back = (Color)1;                     // int -> enum: explicit cast
	io::printfn("key %d %d", (int)Key.SPACE, (int)Key.BANG);
}
