module sample;
import std::io, sample::shapes;

fn void main()
{
	Circle c = { .radius = 2 };
	double a = c.area();
	io::printfn("area %f", a);
}
