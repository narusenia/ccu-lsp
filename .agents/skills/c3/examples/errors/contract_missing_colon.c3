// Wrong habit (C3 <= 0.7 / Javadoc): description right after the condition or param name. Since 0.8.0 the ':' is mandatory: @require x > 0 : "msg", @param x : "doc".
// error: Expected a ':' before the description.
<* @require x > 0 "must be positive" *>
fn void f(int x) {}
