// Wrong habit (C #include / C++ using): calling an imported function unqualified.
// error: Functions from other modules must be prefixed with the module name, please use geom::area instead.
module geom;
fn int area() => 1;
module app;
import geom;
fn int f() => area();
