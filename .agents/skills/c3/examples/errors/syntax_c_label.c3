// Wrong habit (C): `LABEL: for (...)`. The label goes after the keyword: `for LABEL: (...)`.
// error: Expected ';'
fn void f() { OUTER: for (int i = 0; i < 3; i++) { break OUTER; } }
