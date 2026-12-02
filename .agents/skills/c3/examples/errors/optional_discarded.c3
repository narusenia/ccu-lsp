// Wrong habit (C): ignoring a fallible call's result. Handle it or discard explicitly with (void)f().
// error: which is an optional and must be handled
excuse NEG;
fn int? parse(int x) { if (x < 0) return NEG~; return x; }
fn void use() { parse(1); }
