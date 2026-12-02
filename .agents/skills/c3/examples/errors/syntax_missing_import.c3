// Wrong habit: using another module without `import`.
// error: If so please add 'import geom'.
module geom;
fn int area() => 1;
module app;
fn int f() => geom::area();
