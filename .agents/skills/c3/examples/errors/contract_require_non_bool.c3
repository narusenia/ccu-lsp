// Wrong habit (C truthiness): @require x on an int. Conditions must be bool: @require x != 0.
// error: 'int' cannot implicitly be converted to 'bool'
<* @require x *>
fn void f(int x) {}
