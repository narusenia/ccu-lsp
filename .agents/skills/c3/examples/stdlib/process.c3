// expect: code=3 out=out
// expect: captured=[hi]
// expect: rc=0
import std::io, std::os::process;

fn void main()
{
	Process proc = process::spawn({ "sh", "-c", "echo out; exit 3" })!!;
	defer proc.destroy();
	int code = proc.join()!!;
	char[256] buf;
	sz n = proc.read_stdout(&buf[0], buf.len)!!;
	io::printfn("code=%d out=%s", code, ((String)buf[:n]).trim());

	char[64] small;
	String s = process::run_capture_stdout(&small, { "echo", "hi" })!!;
	io::printfn("captured=[%s]", s.trim());

	int rc = process::run({ "true" }, INHERIT_STDIO)!!;
	io::printfn("rc=%d", rc);
}
