// Wrong habit (C++ / C3 <= 0.7): overload != (removed in 0.8.0). Overload == and < only.
// error: For comparisons, use '<' and '==', other comparison operations will be derived from those.
struct Vec { int x; }
fn bool Vec.ne(self, Vec o) @operator(!=) => self.x != o.x;
