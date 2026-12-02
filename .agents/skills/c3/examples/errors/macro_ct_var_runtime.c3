// $-variables only hold compile-time values.
// error: You can only assign constants to a compile time variable.
fn void main() { var $x = 1; int y = 2; $x = y; }
