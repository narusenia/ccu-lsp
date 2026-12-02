// Register cleanup right after acquiring; `!` exits run the defers declared before it.
import std::io;

excuse VALIDATION;

fn int[]? make_buffer(int n)
{
    int[] buf = mem::new_array(int, n);
    defer catch free(buf);           // free only if we leave with an excuse
    if (n > 3) return VALIDATION~;
    foreach (i, &x : buf) *x = (int)i;
    return buf;                      // success: caller owns buf
}

fn void main()
{
    int[] b = make_buffer(3)!!;
    defer free(b);
    io::printfn("len=%d", b.len);
    if (catch err = make_buffer(10)) io::printfn("err=%s", err);
}
// expect: len=3
// expect: err=defer_cleanup::VALIDATION
