// Wrong habit (C/Go): using a fallible result as a plain value. Unwrap with !, !!, ?? or if-try/catch.
// error: It is not possible to cast from 'int?' to 'int'.
excuse NEG;
fn int? parse(int x) { if (x < 0) return NEG~; return x; }
fn void use() { int v = parse(1); }
