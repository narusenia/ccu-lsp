// Contracts on a generic, @if on members, generic reflection.
// expect: 16 8
// expect: false
// expect: true
// expect: constraints::Cell
import std::io;

<* @require Type::kind == SIGNED_INT ||| Type::kind == UNSIGNED_INT : "Integer types only" *>
struct Counter <Type> { Type n; }

// Different parameter name => different group, so Counter's contract does not apply.
struct Cell <Elem>
{
	Elem v;
	long extra @if(Elem::kind == SIGNED_INT);   // present only for signed ints
}

fn void main()
{
	Counter{int} c;      // Counter{float} would fail: "Integer types only"
	io::printfn("%d %d", Cell{int}::size, Cell{double}::size);
	io::printn($defined(Cell{double}.extra));
	io::printn(Cell{int}::is_generic(Cell));
	io::printn(Cell{int}::generic_qname);
}
