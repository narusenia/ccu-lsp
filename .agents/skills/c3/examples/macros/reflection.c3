// Type properties with ::, $reflect for values/members, $Typeof, $defined.
// expect: Point{ x=3 y=4.500000 }
// expect: 16 8 2
// expect: Point reflection::Point
// expect: 8 4 16
// expect: 2d point px
// expect: 1 sum
// expect: 3 GREEN
// expect: true true false true false
import std::io;

struct Point @tag("doc", "2d point")
{
	int x @tag("unit", "px");
	double y;
}
fn int Point.sum(&self) => self.x + (int)self.y;
enum Color { RED, GREEN, BLUE }

macro void dump(value)
{
	var $Type = $Typeof(value);
	io::printf("%s{", $Type::name);
	$foreach $m : $Type::members:
		io::printf(" %s=%s", $m.name, value.$m);   // value.$m reads the member
	$endforeach
	io::printn(" }");
}

fn void main()
{
	Point p = { 3, 4.5 };
	dump(p);
	io::printfn("%d %d %d", Point::size, Point::alignment, Point::members.len);
	io::printfn("%s %s", Point::name, Point::qname);
	io::printfn("%d %d %d", $reflect(Point.y).offset, $reflect(p.x).size, @sizeof(p));
	io::printfn("%s %s", Point::get_tag("doc"), $reflect(Point.x).get_tag("unit"));
	io::printfn("%d %s", Point::methods.len, Point::methods[0]);
	io::printfn("%d %s", Color::len, Color::values[1]);
	$Typeof(p.y) d = 1.5;                       // $Typeof in a type slot
	$Typefrom("int") n = 2;
	typeid t = $Typeof(p.x)::typeid;
	io::printfn("%s %s %s %s %s", t == int::typeid, $defined(p.x), $defined(p.z),
		$defined(p.sum()), $defined(int a = "x"));
}
