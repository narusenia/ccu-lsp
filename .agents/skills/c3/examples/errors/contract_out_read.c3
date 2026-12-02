// Wrong habit: reading through an [out] pointer. Use [inout] if the function reads it.
// error: 'out' parameters may not be read.
<* @param [out] p *>
fn int bump(int* p) { return *p + 1; }
