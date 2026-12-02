#! A shebang line is allowed as the very first line.
// Comments: //, nesting /* */, and <* *> doc comments (parsed + checked).
// expect: clamped 10
import std::io;

/* Block comments /* nest */ unlike C. */

<*
 Clamp a value to an upper bound.
 @param value : "the input"
 @param max : "the upper bound"
 @require max >= 0
 @return "value or max, whichever is smaller"
*>
fn int clamp_max(int value, int max) => value > max ? max : value;

fn void main()
{
	io::printfn("clamped %d", clamp_max(15, 10));
}
