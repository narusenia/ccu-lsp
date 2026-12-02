// expect: loaded 18 bytes
// expect: > line two
// expect: b.log=n=7
// expect: ls sub/c.txt
// expect: base=a.txt ext=txt
import std::io;

fn void? run()
{
	Path dir = path::temp_directory(tmem)!.tappend("c3-skill-files-example")!;
	if (path::exists(dir)) path::rmtree(dir)!;
	path::mkdir(dir, recursive: true)!;
	defer (void)path::rmtree(dir);

	Path p = dir.tappend("a.txt")!;            // Path is an inline String: pass it directly
	file::save(p, "line one\nline two\n")!;
	char[] data = file::load(mem, p)!;         // whole file, heap
	defer free(data);
	io::printfn("loaded %d bytes", data.len);

	File f = file::open(p, "rb")!;
	defer (void)f.close();
	while (try line = io::treadline(&f)) io::printfn("> %s", line);

	File w = file::open(dir.tappend("b.log")!, "w")!;
	io::fprintfn(&w, "n=%d", 7)!;
	w.close()!;
	io::printfn("b.log=%s", (String)file::load_temp(dir.tappend("b.log")!)!);

	path::mkdir(dir.tappend("sub")!)!;
	file::save(dir.tappend("sub", "c.txt")!, "x")!;
	foreach (entry : path::ls(tmem, dir, recursive: true)!)
	{
		if (!path::is_dir(dir.tappend(entry)!)) io::printfn("ls %s", entry);
	}
	io::printfn("base=%s ext=%s", p.basename(), p.extension()!);
}

fn void main()
{
	if (catch err = run()) io::printfn("failed: %s", err);
}
