// Wrong habit: writing through a pointer documented as [in]. [in] is enforced as read-only.
// error: 'in' parameters may not be assigned to.
<* @param [in] p *>
fn void reset(int* p) { *p = 0; }
