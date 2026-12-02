// The @ is part of the name: call @twice(...), not twice(...).
// error: 'twice' could not be found, did you perhaps want '@twice'?
macro @twice(#e) { #e; #e; }
fn void main() { int i; twice(i++); }
