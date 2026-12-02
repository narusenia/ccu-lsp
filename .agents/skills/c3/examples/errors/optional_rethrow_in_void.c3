// Wrong habit: using `!` in a function that does not return an Optional (e.g. main). Use `!!` or handle it, or make the function return T?.
// error: Did you intend to use '!!' instead?
excuse NEG;
fn int? parse(int x) { if (x < 0) return NEG~; return x; }
fn void main() { int v = parse(1)!; }
