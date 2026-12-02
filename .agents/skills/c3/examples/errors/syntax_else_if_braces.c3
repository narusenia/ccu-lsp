// Wrong habit (C): brace-less `else if`. Every else / else if branch needs { }.
// error: An 'else if' must use '{ }' even around a single statement.
fn void f(int x) { if (x == 0) { x++; } else if (x == 1) x++; }
