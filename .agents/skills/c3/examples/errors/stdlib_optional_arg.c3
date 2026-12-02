// Wrong habit: passing an optional (T?) to io::printfn. The whole call becomes optional and must not be discarded.
// error: The result of this call is optional due to its argument(s).
import std::io;
fn void main() { int? x = "5".to_int(); io::printfn("%d", x); }
