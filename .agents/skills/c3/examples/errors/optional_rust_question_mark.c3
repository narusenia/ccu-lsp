// Wrong habit (Rust): `expr?` to propagate. C3 rethrows with a postfix `!`: parse(x)!
// error: An expression was expected.
excuse NEG;
fn int? parse(int x) { if (x < 0) return NEG~; return x; }
fn int? twice(int x) { int v = parse(x)?; return v * 2; }
