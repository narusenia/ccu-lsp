// @feat / $feat, attrmacro, @builtin, call-site @inline, $embed, $expand.
// expect: 3 10 not windows 16
// expect: posix
// expect: only_win removed
// expect: 42 true
import std::io;

attrmacro @Hot = @inline, @nostrip;          // attribute alias ("attrdef" still accepted)
attrmacro @Aligned(x) = @align(x);
struct Blob @Aligned(16) { int a; }

macro int @clamp_add(int a, int b) @builtin => a + b > 10 ? 10 : a + b;
fn int add(int a, int b) @Hot => a + b;
fn void only_posix() @feat(POSIX) { io::printn("posix"); }
fn void only_win() @feat(WIN32) { io::printn("win"); }   // removed on non-Windows
const String OS = $feat(WIN32) ? "windows" : "not windows";
const char[*] SELF = $embed("attributes.c3");            // path relative to this file
$expand(`fn int generated() => 42;`);                   // string -> code

fn void main()
{
	io::printfn("%d %d %s %d", add(1, 2) @inline, @clamp_add(7, 8), OS, Blob::alignment);
	$if $feat(POSIX):
		only_posix();
	$endif
	$if $defined(only_win):
		io::printn("only_win defined");
	$else
		io::printn("only_win removed");
	$endif
	io::printfn("%d %s", generated(), SELF.len > 0);
}
