// Wrong habit (C++/Java/Go-ish): define methods inside the struct body.
// Correct: fn void Counter.inc(&self) { self.n++; }  at top level
// error: A type name was expected here.
struct Counter
{
	int n;
	fn void inc(&self) { self.n++; }
}
