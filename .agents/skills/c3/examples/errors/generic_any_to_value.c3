// Wrong habit: read an any as the value directly.
// Correct: int x = *(int*)a;  or  int x = a.to(int)!!;  or  int* p = anycast(a, int)!!;
// error: You cannot cast 'any' to 'int'.
fn void main() { int i; any a = &i; int x = a; }
