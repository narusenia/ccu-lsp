// Heap allocation with the default allocator `mem`: mem::new / alloc / new_array, released with free.
import std::io;

struct Point { int x, y; }

fn void main()
{
    Point* p = mem::new(Point, { .x = 1, .y = 2 });   // zeroed + optional initializer
    defer free(p);
    int* raw = mem::alloc(int);                       // uninitialized
    defer free(raw);
    *raw = 5;
    int[] xs = mem::new_array(int, 4);                // returns a slice, zeroed
    defer free(xs);                                   // free takes the slice directly
    xs[3] = p.y + *raw;
    void* bytes = malloc(Point::size);                // C-style; `Type::size`, not sizeof
    defer free(bytes);
    io::printfn("%d %d", xs[3], xs.len);
}
// expect: 7 4
