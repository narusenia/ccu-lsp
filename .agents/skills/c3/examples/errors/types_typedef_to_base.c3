// Wrong habit: expecting a typedef to convert back to its base type. Cast, or use `typedef X = inline T`.
// error: Implicitly casting 'UserId' to 'int' is not permitted
typedef UserId = int;
fn void f(UserId id) { int x = id; }
