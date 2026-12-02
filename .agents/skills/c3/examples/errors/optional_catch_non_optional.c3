// Wrong habit: if (catch ...) on a value that cannot fail. Only Optionals can be caught.
// error: This expression is not optional, did you add it by mistake?
fn void use() { if (catch err = 1) {} }
