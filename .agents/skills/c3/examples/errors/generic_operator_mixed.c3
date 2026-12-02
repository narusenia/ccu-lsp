// @operator(+) with Vec param does not cover Vec + int; add another overload or @operator_s.
// error: Cannot do the addition 'Vec' + 'int'.
struct Vec { int x; }
fn Vec Vec.add(self, Vec o) @operator(+) => { self.x + o.x };
fn void main() { Vec a; Vec c = a + 1; }
