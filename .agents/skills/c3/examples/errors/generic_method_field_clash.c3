// Wrong habit (Java getters, C# properties): method named like a field.
// error: 'Counter' already has a field with the same name.
struct Counter { int n; }
fn int Counter.n(&self) => self.n;
