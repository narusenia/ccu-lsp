// Wrong habit (C++/Java/JS exceptions): try { } catch (e) { }. C3 has no exceptions; use if (catch err = f()) or `??`.
// error: 'try' can only be used when unwrapping an optional
excuse NEG;
fn int? parse(int x) { if (x < 0) return NEG~; return x; }
fn int safe(int x) { try { return parse(x); } catch (e) { return 0; } }
