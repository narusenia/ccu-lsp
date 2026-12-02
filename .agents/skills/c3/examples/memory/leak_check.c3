// Leak checks: @assert_leak aborts on leaks (safe builds); TrackingAllocator reports what is still live.
import std::io;

fn void main()
{
    @assert_leak()
    {
        int* p = mem::new(int);
        free(p);                            // remove this line and the program aborts
    };

    TrackingAllocator t;
    t.init(mem);
    defer t.free();
    int* a = alloc::new(&t, int);
    int* b = alloc::new(&t, int);
    alloc::free(&t, a);
    io::printfn("live allocations: %d", t.allocation_count());
    alloc::free(&t, b);
    io::printfn("leaks: %s", t.has_leaks());
}
// expect: live allocations: 1
// expect: leaks: false
