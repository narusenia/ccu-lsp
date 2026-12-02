// Wrong habit (C++): `operator+` method name. C3 uses a normal method plus @operator(+).
// Correct: fn Vec Vec.add(self, Vec o) @operator(+) => ...;
// error: Expected '('.
struct Vec { int x; }
fn Vec Vec.operator+(self, Vec o) => { self.x + o.x };
