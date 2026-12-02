// Wrong habit: mismatched printf verbs. Format strings are checked at compile time; use %s for strings and any value.
// error: Expected a number here, but it was a value of type 'String'.
import std::io;
fn void main() { io::printfn("%d", "str"); }
