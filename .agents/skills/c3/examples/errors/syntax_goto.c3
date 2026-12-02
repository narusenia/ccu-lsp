// Wrong habit (C): `goto`. Use labelled break/continue, `do LABEL: { }` or defer.
// error: Expected a type here.
fn void f() { goto end; }
