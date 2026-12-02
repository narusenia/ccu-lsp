// Wrong habit: several contract tags on one line. Put each @tag on its own line inside <* *>.
// error: Expected the end of the contract here.
<* @param [out] p @ensure *p > 0 *>
fn void init(int* p) { *p = 1; }
