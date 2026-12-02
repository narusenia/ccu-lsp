// Wrong habit: combining unwraps with ||. Only && chains are allowed in if (try ...).
// error: Expected ')'.
excuse NEG;
fn int? parse(int x) { if (x < 0) return NEG~; return x; }
fn void use() { int? a = parse(1); int? b = parse(2); if (try a || try b) {} }
