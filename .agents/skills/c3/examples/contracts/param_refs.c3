// @param [in]/[out]/[inout] and the `&` (non-null) forms are checked by the compiler.
import std::io;

struct Stats { int min, max; }

<*
 @param xs : "values to scan"
 @param [&out] s : "written only (never read), non-null"
 @require xs.len > 0
*>
fn void stats(int[] xs, Stats* s)
{
    int lo = xs[0];
    int hi = xs[0];
    foreach (x : xs)
    {
        if (x < lo) lo = x;
        if (x > hi) hi = x;
    }
    s.min = lo;                    // reading s.min here would be a compile error
    s.max = hi;
}

<* @param [&inout] counter *>
fn void bump(int* counter) => (*counter)++;

fn void main()
{
    Stats s;
    stats({ 4, -2, 9 }, &s);
    int n = 1;
    bump(&n);
    io::printfn("%d..%d n=%d", s.min, s.max, n);
}
// expect: -2..9 n=2
