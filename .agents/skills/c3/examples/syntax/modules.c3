// Module sections, imports, `::` prefixes and @private. One file may hold several modules.
// expect: area 6
// expect: box 3
// expect: util 2
module geom;
struct Box { int w; int h; }
fn int area(Box b) => b.w * b.h;
fn int helper() @private => 42;          // visible only inside module `geom`

module lib::util;
fn int one() => 1;

module app;
import std::io;                          // `::` separators, never `.`
import geom, lib;                        // importing `lib` also imports `lib::util`

fn void main()
{
	Box b = { 2, 3 };                    // types: no prefix needed
	io::printfn("area %d", geom::area(b)); // functions/globals/consts: prefix required
	geom::Box c = { .w = 3 };            // prefix allowed on types (needed if ambiguous)
	io::printfn("box %d", c.w);
	io::printfn("util %d", util::one() + lib::util::one()); // last path segment suffices
}
