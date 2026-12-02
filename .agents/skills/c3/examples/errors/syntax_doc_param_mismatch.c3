// Wrong habit: treating <* *> as free-form like /** */. @param names are checked.
// error: There is no parameter 'y', did you misspell it?
<*
 @param y : "not a real parameter"
*>
fn void f(int x) {}
