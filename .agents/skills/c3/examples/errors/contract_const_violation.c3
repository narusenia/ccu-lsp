// Wrong habit: assuming @require is only a comment. Constant arguments that violate it fail to compile.
// error: @require "x > 0" violated
<* @require x > 0 *>
fn int pos(int x) => x;
fn void use() { pos(0); }
