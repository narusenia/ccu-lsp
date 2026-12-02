// Wrong habit (C): function names decaying to pointers. Write `&dbl`.
// error: A function name cannot be used as a value, did you want to pass it by pointer?
alias IntFn = fn int(int);
fn int dbl(int x) => x * 2;
fn void f() { IntFn g = dbl; }
