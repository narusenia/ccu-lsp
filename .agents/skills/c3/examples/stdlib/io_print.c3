// expect: no newline|with newline
// expect: n=42 s=x f=3.14 hex=ff
// expect: ints=[1, 2, 3]
import std::io;

fn void main()
{
	io::print("no newline|");             // print: no newline, any type
	io::printn("with newline");            // printn: newline (NOT println)
	io::printfn("n=%d s=%s f=%.2f hex=%x", 42, "x", 3.14159, 255); // printf + newline
	io::printf("ints=%s\n", (int[]){ 1, 2, 3 }); // %s prints any value, incl. slices
	io::eprintfn("to stderr: %d", 1);      // eprint/eprintn/eprintf/eprintfn
}
