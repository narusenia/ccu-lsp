// Optionals propagate through expressions and calls; a call with an empty argument is skipped.
import std::io;

excuse MISSING, WRAPPED;

fn int? lookup(int key)
{
    if (key == 0) return MISSING~;
    return key * 10;
}

fn int add_one(int x)
{
    io::printn("add_one called");
    return x + 1;
}

fn void main()
{
    int? sum = lookup(1) + lookup(0);       // whole expression is `int?`
    io::printfn("sum empty: %s", !@ok(sum));
    int? r = add_one(lookup(0));            // add_one is NOT called
    io::printfn("r=%s", @catch(r));
    int? w = lookup(0) ?? WRAPPED~;         // replace the excuse
    io::printfn("w=%s", @catch(w));
    (void)lookup(0);                        // explicitly discard
}
// expect: sum empty: true
// expect: r=propagation::MISSING
// expect: w=propagation::WRAPPED
