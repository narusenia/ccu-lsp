module app;
import std::io, mathx, dirlib;

fn void main()
{
	Vec2 v = { 1, 2 };
	io::printfn("%d %d %s", mathx::square(3), v.dot(v), dirlib::greeting());
}
