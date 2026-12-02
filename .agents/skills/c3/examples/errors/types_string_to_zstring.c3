// Wrong habit (C): passing a String where a NUL-terminated ZString is needed. Cast explicitly (ensure \0).
// error: Implicitly casting 'String' to 'ZString' is not permitted.
fn void f(String s) { ZString z = s; }
