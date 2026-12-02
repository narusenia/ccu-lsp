// $if / $switch / $for / $foreach / $assert / $echo / $error / &&&.
// expect: signed float struct
// expect: 0 1 2
// expect: RED GREEN BLUE
import std::io;

enum Color { RED, GREEN, BLUE }
struct Point { int x; }

macro String describe($Type)
{
	$switch $Type::kind:
		$case SIGNED_INT: return "signed";
		$case FLOAT: return "float";
		$case STRUCT: return "struct";
		$default:
			$error "describe(): unsupported type %s", $Type::name;
	$endswitch
}

fn void main()
{
	io::printfn("%s %s %s", describe(int), describe(float), describe(Point));
	$for var $i = 0; $i < 3; $i++:           // colon, no braces
		io::printf("%d ", $i);
	$endfor
	io::printn();
	$foreach $c : Color::values:
		io::printf("%s ", $c);
	$endforeach
	io::printn();
	$assert Color::len == 3 : "three colors";   // not $assert(x, "msg")
	$if $defined(Point.y) &&& Point.y::size > 4:  // &&& skips checking the RHS
		io::printn("never");
	$endif
	$echo "compile_time.c3: $echo prints while compiling";
}
