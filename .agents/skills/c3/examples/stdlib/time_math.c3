// expect: slept true
// expect: 4.000000 9 2 10 1024.000000
// expect: 3.1416 2.000000 3.000000
import std::io, std::time, std::time::clock, std::thread, std::math;

fn void main()
{
	Clock c = clock::now();                // monotonic, for measuring
	thread::sleep_ms(5);
	NanoDuration d = c.mark();
	io::printfn("slept %s", d.to_ms() >= 5);
	Time t0 = time::now();                 // wall clock, microseconds
	assert(t0 + time::sec(1) > t0);

	io::printfn("%s %s %s %s %s", math::sqrt(16.0), math::max(3, 9), math::abs(-2), math::clamp(15, 0, 10), math::pow(2.0, 10));
	io::printfn("%.4f %s %s", math::PI, math::floor(2.7), math::round(2.5));
	int r = rand(10);                      // @builtin: no prefix; 0 <= r < 10
	assert(r >= 0 && r < 10);
}
