module ccu::project::discovery_test;
import std::io, std::collections::list, std::sort, ccu::project;

fn void installed_dir_from_version_output() @test
{
	String out = "C3 Compiler Version:       0.8.6\nInstalled directory:       /opt/c3c/0.8.6\nGit Hash:                  f86c\n";
	@pool()
	{
		test::eq(project::installed_dir(out)!!, "/opt/c3c/0.8.6");
		test::@check(@catch(project::installed_dir("C3 Compiler Version: 0.8.6\n")) == NOT_FOUND);
	};
}

fn void stdlib_path_overrides_c3c() @test
{
	String dir = project::find_stdlib(mem, "/nonexistent/c3c", "/my/std");
	defer dir.free(mem);
	test::eq(dir, "/my/std");
}

fn void missing_c3c_gives_no_stdlib() @test
{
	test::eq(project::find_stdlib(mem, "/nonexistent/c3c", ""), "");
}

<*
 Creates a fresh directory with `files` (relative paths) and returns it.
*>
fn Path make_tree(String name, String[] files)
{
	Path dir = path::temp_directory(tmem)!!.tappend(name)!!;
	if (path::exists(dir)) path::rmtree(dir)!!;
	foreach (f : files)
	{
		Path p = dir.tappend(f)!!;
		path::mkdir(p.parent()!!, recursive: true)!!;
		file::save(p, "module m;")!!;
	}
	return dir;
}

<*
 The found sources relative to `root`, sorted.
*>
fn String[] found(String root)
{
	List{String} list = project::find_sources(tmem, root);
	String[] rel = list.array_view();
	foreach (&r : rel) *r = (*r)[root.len + 1..];
	quicksort(rel, fn int(String a, String b) => a.compare_to(b));
	return rel;
}

fn void sources_without_project_json() @test => @pool()
{
	Path dir = make_tree("ccu-discovery-plain", { "a.c3", "sub/b.c3i", "sub/c.txt" });
	defer (void)path::rmtree(dir);
	String[] rel = found(dir);
	test::eq(rel.len, 2);
	test::eq(rel[0], "a.c3");
	test::eq(rel[1], "sub/b.c3i");
}

fn void sources_from_project_json() @test => @pool()
{
	Path dir = make_tree("ccu-discovery-project", { "src/a.c3", "src/deep/b.c3", "lib/c.c3", "lib/deep/d.c3", "one/e.c3", "f.c3", "skipped/g.c3" });
	defer (void)path::rmtree(dir);
	file::save(dir.tappend("project.json")!!, `{ // c3c allows comments
		"sources": [ "src/**", "lib/*.c3", "one", "f.c3", "missing.c3" ] }`)!!;
	String[] rel = found(dir);
	test::eq(rel.len, 5);
	test::eq(rel[0], "f.c3");
	test::eq(rel[1], "lib/c.c3");
	test::eq(rel[2], "one/e.c3");
	test::eq(rel[3], "src/a.c3");
	test::eq(rel[4], "src/deep/b.c3");
}

fn void library_names_of_dependency_entries() @test
{
	test::eq(project::library_name("mathx"), "mathx");
	test::eq(project::library_name("c3lang/sqlite3@1.0.0"), "sqlite3");
	test::eq(project::library_name("https://example.com:c3lang/sqlite3@1.0.0:abcd"), "sqlite3");
}

<*
 test/fixtures/with_lib depends on a zipped library (mathx.c3l) and a directory one (dirlib.c3l);
 lib/unused.c3l is not a dependency.
*>
fn void finds_sources_of_dependency_libraries() @test
{
	@pool()
	{
		List{String} files = project::find_library_sources(tmem, "test/fixtures/with_lib");
		test::eq(files.len(), 2);
		bool zipped;
		bool dir;
		foreach (f : files)
		{
			if (f.ends_with("/ccu-lsp/c3l/mathx.c3l/mathx.c3")) zipped = true;
			if (f == "test/fixtures/with_lib/lib/dirlib.c3l/src/greet.c3") dir = true;
		}
		test::@check(zipped, "the zipped library is extracted: %s", files);
		test::@check(dir, "the directory library is read in place: %s", files);
		test::@check(file::is_file(files[0]) && file::is_file(files[1]));
		test::eq(project::find_library_sources(tmem, "test/fixtures/sample").len(), 0);
	};
}
