// @dynamic on a builtin + explicit interface cast, runtime typeid props, &[] address-of, @operator_r.
// expect: 4
// expect: int!
// expect: 9
import std::io;
interface Named { fn String nm(); }
fn String int.nm(&self) @dynamic => "int!";
struct Bag { int[4] v; }
fn int Bag.get(&self, sz i) @operator([]) => self.v[i];
fn int* Bag.ref(&self, sz i) @operator(&[]) => &self.v[i];
struct Num { int v; }
fn Num Num.rsub(self, int k) @operator_r(-) => { k - self.v };
fn void main()
{
	int i = 3;
	any a = &i;
	io::printn(a.type.size);
	Named n = (Named)&i;
	io::printn(n.nm());
	Bag b;
	int* p = &b[1];
	*p = 4;
	io::printn(b[1]);
	Num x = { 1 };
	Num y = 10 - x;
	io::printn(y.v);
}
