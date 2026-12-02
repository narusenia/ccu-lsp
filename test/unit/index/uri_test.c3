module ccu::index::uri_test;
import ccu::index;

fn void uri_and_path_round_trip() @test => @pool()
{
	test::eq(index::uri_to_path(tmem, "file:///w/main%20file.c3"), "/w/main file.c3");
	test::eq(index::uri_to_path(tmem, "file://localhost/w/a.c3"), "/w/a.c3");
	test::eq(index::uri_to_path(tmem, "file:///w/bad%2"), "/w/bad%2");
	test::eq(index::path_to_uri(tmem, "/w/a b+c.c3"), "file:///w/a%20b%2Bc.c3");
	test::eq(index::uri_to_path(tmem, index::path_to_uri(tmem, "/w/ä 1.c3")), "/w/ä 1.c3");
}
