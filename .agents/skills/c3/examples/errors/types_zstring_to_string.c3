// Wrong habit: assigning a ZString (char*) to a String. Use .str_view().
// error: It is not possible to cast a ZString to a String but you can use .str_view() to do the conversion.
fn void f(ZString z) { String s = z; }
