// Wrong habit (C): brace-less if body on the next line. Same line or { }.
// error: The 'then' part of a single line if-statement must start on the same line as the 'if' or use '{ }'
fn void f(int x) {
	if (x == 0)
		x++;
}
