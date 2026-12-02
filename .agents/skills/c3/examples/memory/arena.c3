// DynamicArenaAllocator: many allocations, one free/reset. Pass `&arena` wherever an Allocator is expected.
import std::io;

fn void main()
{
    DynamicArenaAllocator arena;
    arena.init(mem, 1024);                 // backing allocator, page size
    defer arena.free();
    for (int round = 0; round < 3; round++)
    {
        int[] xs = alloc::new_array(&arena, int, 100);
        String s = string::format(&arena, "round %d len %d", round, xs.len);
        if (round == 2) io::printn(s);
        arena.reset();                     // drop everything at once, no per-object free
    }
    mem::@scoped(&arena)                   // make the arena the `mem` for this block
    {
        int* p = mem::new(int);            // allocated in the arena
        *p = 9;
        io::printfn("scoped %d", *p);
    };
}
// expect: round 2 len 100
// expect: scoped 9
