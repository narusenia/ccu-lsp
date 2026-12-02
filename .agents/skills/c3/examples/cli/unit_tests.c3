// Check-only here; run with `c3c compile-test unit_tests.c3` or, in a project, `c3c test`.
module unit_tests;

fn int twice(int x) => x * 2;

fn void twice_works() @test               // @test on a function...
{
	assert(twice(2) == 4, "twice broken");
	test::eq(twice(3), 6);                // test::eq prints both values on failure
}

fn void bench_twice() @benchmark          // run with `c3c compile-benchmark` / `c3c benchmark`
{
	twice(21);
}
