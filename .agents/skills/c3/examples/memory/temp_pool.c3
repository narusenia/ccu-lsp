// Temp allocator: t-prefixed helpers allocate on `tmem`, freed in bulk when the enclosing @pool exits.
import std::io;

fn int total_len(String a, String b) => @pool()
{
    String joined = a.tconcat(b);               // temp: no free
    String msg = string::tformat("<%s>", joined);
    int[] scratch = mem::temp_array(int, 8);
    return (int)msg.len + (int)scratch.len;
}

fn void main()
{
    io::printfn("%d", total_len("ab", "cd"));
    @pool()
    {
        String s = string::format(tmem, "%d+%d", 1, 2);   // same as tformat
        io::printn(s);
    };                                          // note the `;` after the body
}
// expect: 14
// expect: 1+2
