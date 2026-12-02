// Wrong habit (Zig): `try f()` prefix. In C3 `try` only appears in if/while conditions; propagate with f()!
// error: 'try' can only be used in if/while conditionals or defer
excuse NEG;
fn int? parse(int x) { if (x < 0) return NEG~; return x; }
fn int? twice(int x) { int v = try parse(x); return v * 2; }
