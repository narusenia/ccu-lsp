// Wrong habit: converting Path to String before passing it. Path is an inline String; pass it directly (or cast (String)p).
// error: There is no member or method 'str_view' on 'Path'
import std::io;
fn void main() { Path p = path::tnew("a.txt")!!; file::save(p.str_view(), "x")!!; }
