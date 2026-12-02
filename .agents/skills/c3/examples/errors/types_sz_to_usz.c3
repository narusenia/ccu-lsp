// Wrong habit (C size_t): storing sizes as unsigned. Sizes are signed `sz`; `usz` needs a cast.
// error: cannot implicitly be narrowed to 'usz'
fn void f(sz n) { usz m = n; }
