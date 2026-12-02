// Wrong habit: println (Rust/Java/Go). C3 has io::printn and io::printfn.
// error: 'io::println' could not be found, did you perhaps want 'io::printfn' or 'io::printn'?
import std::io;
fn void main() { io::println("x"); }
