// Wrong habit (GCC __attribute__((pure)) as a hint only): @pure is checked; pure functions may not touch globals.
// error: '@pure' functions may not access globals.
int counter;
<* @pure *>
fn int next() { return ++counter; }
