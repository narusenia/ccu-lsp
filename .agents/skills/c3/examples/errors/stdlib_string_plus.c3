// Wrong habit: concatenating strings with +. Use s.concat(mem, t), s.tconcat(t), string::tformat or DString.
// error: Cannot do the addition 'String' + 'String'.
import std::io;
fn void main() { String s = "a"; String t = s + "b"; }
