// Wrong habit (0.7 / Go named types): literals assigned to a typedef. Cast, or declare it @constinit.
// error: Implicitly casting 'int' to 'UserId' is not permitted
typedef UserId = int;
fn void f() { UserId id = 0; }
