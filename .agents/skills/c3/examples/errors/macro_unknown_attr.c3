// Wrong habit (GCC __attribute__ names / Rust #[inline(always)]): unknown attributes.
// Correct: @inline (or define your own with `attrmacro @Hot = @inline;`)
// error: This is not a known valid attribute name.
fn int f() @always_inline => 1;
