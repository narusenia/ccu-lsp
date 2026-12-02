// Wrong habit: passing null to a [&...] parameter. The `&` means non-null and is checked.
// error: You may not pass null to the '&' parameter.
<* @param [&in] p *>
fn int get(int* p) => *p;
fn void use() { get(null); }
