// Methods: Type.name, &self / self, builtin types, enums, explicit call form.
// expect: 3 42 he DOWN
// expect: 8
import std::io;

struct Counter { int n; }
fn void Counter.inc(&self) { self.n++; }     // &self: non-null Counter*
fn int Counter.get(self) => self.n;          // self: by value
fn int int.twice(self) => self * 2;          // methods on builtin types work
fn String String.head(self) => self[:2];
enum Dir { UP, DOWN }
fn Dir Dir.flip(self) => self == UP ? DOWN : UP;

fn void main()
{
	Counter c;
	c.inc();
	Counter.inc(&c);             // explicit form uses '.', not '::'
	Counter* p = &c;
	p.inc();                     // dot works on pointers too (no '->')
	io::printfn("%d %d %s %s", c.get(), (21).twice(), "hello".head(), Dir.UP.flip());
	int x = 4;
	io::printn(x.twice());
}
