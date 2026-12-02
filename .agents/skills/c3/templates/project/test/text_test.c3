module greeter::text_test @test;          // @test on the module marks every fn in it
import greeter::text;

fn void greeting_formats()
{
	test::eq(text::greeting(tmem, "c3"), "Hello, c3!");
}
