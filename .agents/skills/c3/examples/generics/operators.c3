// @operator overloads: arithmetic, ==, <, [], &[], []=, len.
// expect: 5 8 / 2 4 / -1 / false true true
// expect: 0:7 1:0 2:0 3:9 | 10
import std::io;

struct Vec2 { int x, y; }
fn Vec2 Vec2.add(self, Vec2 o) @operator(+) => { self.x + o.x, self.y + o.y };
fn Vec2 Vec2.neg(self) @operator(-) => { -self.x, -self.y };
fn Vec2 Vec2.scale(self, int k) @operator_s(*) => { self.x * k, self.y * k };
fn bool Vec2.eq(self, Vec2 o) @operator(==) => self.x == o.x && self.y == o.y;
fn bool Vec2.less(self, Vec2 o) @operator(<) => self.x < o.x;

struct Bag { int[4] v; }
fn int Bag.get(&self, sz i) @operator([]) => self.v[i];
fn int* Bag.ref(&self, sz i) @operator(&[]) => &self.v[i];
fn void Bag.set(&self, sz i, int x) @operator([]=) { self.v[i] = x; }
fn sz Bag.len(&self) @operator(len) => self.v.len;

fn void main()
{
	Vec2 a = { 1, 2 };
	Vec2 b = { 3, 4 };
	Vec2 c = a + b;
	c += a;                    // += derived from +
	Vec2 d = 2 * a;            // @operator_s: both int*Vec2 and Vec2*int
	Vec2 n = -a;
	io::printfn("%d %d / %d %d / %d / %s %s %s", c.x, c.y, d.x, d.y, n.x, a == b, a != b, a <= b);
	Bag bag;
	bag[0] = 7;
	bag[^1] = 9;               // ^1 needs @operator(len)
	foreach (i, v : bag) io::printf("%d:%d ", i, v);
	foreach (&r : bag) *r += 1;   // by-ref foreach needs &[]
	io::printfn("| %d", bag[3]);
}
