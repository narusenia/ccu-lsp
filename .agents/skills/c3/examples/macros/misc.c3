// Raw vaargs ($vaarg[^1], ...$vaarg), valueless $switch, +++, $assert(cond), visibility attrs, module @feat.
// expect: abcd 9 6 big 10
module app @feat(POSIX);
import std::io;
fn int helper() @local => 1;
fn int priv() @private => 2;
fn int weakf() @weak => 3;
fn int exported() @export("my_exported") => 4;
macro last(...) => $vaarg[^1];
macro fwd(...) => add3(...$vaarg);
fn int add3(int a, int b, int c) => a + b + c;
macro String kind($x)
{
	$switch:
		$case $x > 10: return "big";
		$default: return "small";
	$endswitch
}
fn void main()
{
	$assert(1 == 1);
	String $s = "ab" +++ "cd";
	io::printfn("%s %d %d %s %d", $s, last(1, 2, 9), fwd(1, 2, 3), kind(20), helper() + priv() + weakf() + exported());
}
