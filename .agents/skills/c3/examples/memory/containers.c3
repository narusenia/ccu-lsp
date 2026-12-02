// Containers: init with an allocator (or tinit), free when done. An un-inited List uses tmem implicitly.
import std::io;
import std::collections::list;

fn void main()
{
    List{int} heap_list;
    heap_list.init(mem);
    defer heap_list.free();
    heap_list.push(1);
    heap_list.push(2);

    @pool()
    {
        List{String} names;
        names.tinit();                      // temp-backed, freed by @pool
        names.push("a");
        DString d;                          // implicitly temp-allocated on first append
        d.appendf("%d items", heap_list.len());
        io::printn(d.str_view());
    };
}
// expect: 2 items
