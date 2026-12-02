// Wrong habit (C): silently truncating `char c = some_int;`. Narrowing needs a cast.
// error: 'int' cannot implicitly be narrowed to 'char', but you may use a cast.
fn void f(int i) { char c = i; }
