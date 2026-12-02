// Stdlib convention: an allocating function takes `Allocator` first; the caller picks mem or tmem and owns the result.
import std::io;

fn int[] range(Allocator a, int n)
{
    int[] r = alloc::new_array(a, int, n);    // alloc:: versions take the allocator explicitly
    foreach (i, &x : r) *x = (int)i;
    return r;
}

fn void main()
{
    int[] h = range(mem, 3);
    defer alloc::free(mem, h);                // free with the same allocator
    String s = string::format(mem, "%s-%d", "id", h[2]);
    defer s.free(mem);                        // String.free needs the allocator too
    String c = s.concat(mem, "!");
    defer free(c);                            // plain free == free through `mem`
    io::printn(c);
}
// expect: id-2!
