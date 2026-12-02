// Resource handling: open with `!`, close with `defer` right after; stdlib faults live in modules (io::FILE_NOT_FOUND).
import std::io;

excuse UNREADABLE;

fn sz? count_bytes(String path)
{
    File f = file::open(path, "rb")!;    // on failure: return io::FILE_NOT_FOUND~ etc.
    defer (void)f.close();               // runs on every later exit, including `!`
    char[64] buf;
    sz total;
    while (true)
    {
        sz n = f.read(&buf)!;
        if (n == 0) break;               // 0.8.4+: read returns 0 at EOF (no io::EOF)
        total += n;
    }
    return total;
}

fn sz? count_or_remap(String path)
{
    return count_bytes(path) ?? UNREADABLE~!;   // remap the excuse, then rethrow
}

fn void main()
{
    if (catch err = count_bytes("/definitely/missing.txt"))
    {
        if (err == io::FILE_NOT_FOUND) io::printn("not found");
    }
    io::printfn("remapped=%s", @catch(count_or_remap("/definitely/missing.txt")));
}
// expect: not found
// expect: remapped=file_resource::UNREADABLE
