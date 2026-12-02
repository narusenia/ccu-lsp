// Wrong habit: inventing APIs (read_all, read_to_string, readFile). Use file::load(alloc, path) or file::load_temp(path).
// error: 'read_all' could not be found in std::io::file.
import std::io;
fn void main() { char[] d = file::read_all("x")!!; }
