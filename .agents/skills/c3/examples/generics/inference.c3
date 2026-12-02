// Inference only from the assigned-to type (also through pointers).
// expect: 5
// expect: 7
// expect: 1
import std::io, std::collections::list, std::collections::map;

struct Cell <Type> { Type v; }
fn Cell make(Type v) <Type> => { v };
fn Cell* new_cell(Type v) <Type>
{
	Cell* c = mem::new(Cell);
	c.v = v;
	return c;
}

alias IntList = List{int};
alias Grid = List{IntList};          // nested instance: go through an alias
alias Scores = HashMap{String, int};

fn void main()
{
	Cell{int}* c = new_cell(5);         // inferred new_cell{int}
	io::printn(c.v);
	free(c);
	Cell{int} d = make(7);              // inferred make{int}
	io::printn(d.v);
	Grid g;
	Scores s;
	s.init(mem);
	s.set("a", 1);
	io::printn(s.get("a")!!);
	s.free();
}
