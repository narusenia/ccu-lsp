// Wrong habit: calling a @private function from another module.
// error: The function 'geom::secret' is '@private' and not visible from other modules.
module geom;
fn int secret() @private => 42;
module app;
import geom;
fn int f() => geom::secret();
