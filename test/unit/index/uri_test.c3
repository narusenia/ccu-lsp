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

fn void windows_drive_paths() @test => @pool()
{
	test::eq(index::uri_to_path(tmem, "file:///C%3A/w/a.c3"), "C:/w/a.c3");
	test::eq(index::uri_to_path(tmem, "file:///C:/w/a.c3"), "C:/w/a.c3");
	test::eq(index::path_to_uri(tmem, "C:/w/a b.c3"), "file:///C:/w/a%20b.c3");
	test::@check(index::is_absolute_path("C:/w") && index::is_absolute_path("c:\\w") && index::is_absolute_path("\\\\srv\\share"));
	test::@check(index::is_absolute_path("/w") && !index::is_absolute_path("src/**") && !index::is_absolute_path("C:"));
	$if env::WIN32:
		// Separators and the drive letter are normalized only on Windows.
		test::eq(index::uri_to_path(tmem, "file:///c%3A/w/a.c3"), "C:/w/a.c3");
		test::eq(index::path_to_uri(tmem, "c:\\w\\a.c3"), "file:///C:/w/a.c3");
		test::eq(index::normalize_path(tmem, "d:\\a\\b"), "D:/a/b");
	$endif
}
