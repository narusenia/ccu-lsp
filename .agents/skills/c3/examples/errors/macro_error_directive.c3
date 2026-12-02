// $error/$assert fire at compile time; this is the intended way to reject bad macro input.
// error: check() needs a signed integer, got float
macro check($Type)
{
	$if $Type::kind != SIGNED_INT:
		$error "check() needs a signed integer, got %s", $Type::name;
	$endif
}
fn void main() { check(float); }
