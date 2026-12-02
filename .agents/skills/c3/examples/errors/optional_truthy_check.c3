// Wrong habit (C/JS null check): if (opt). Test with if (try opt), if (catch opt) or @ok(opt).
// error: The expression may not be an optional, but was 'int?'.
excuse NEG;
fn int? parse(int x) { if (x < 0) return NEG~; return x; }
fn void use() { int? a = parse(1); if (a) {} }
