// Wrong habit (Python/Swift): named arguments in any order. They must follow declaration order.
// error: Named arguments must always be declared in order.
fn int area(int w, int h) => w * h;
fn int f() => area(h: 5, w: 4);
