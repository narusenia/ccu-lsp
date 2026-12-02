// Wrong habit: s.len() like Rust/Go len(s). String/slice length is the field .len.
// error: This value cannot be invoked, did you accidentally add ()?
import std::io;
fn void main() { String s = "ab"; io::printn(s.len()); }
