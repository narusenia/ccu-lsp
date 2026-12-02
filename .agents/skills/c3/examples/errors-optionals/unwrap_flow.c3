// if-catch that exits the scope unwraps the variable for the rest of the block.
import std::io;

excuse EMPTY;

fn int? first(int[] xs)
{
    if (!xs.len) return EMPTY~;
    return xs[0];
}

fn int? doubled_first(int[] xs)
{
    int? f = first(xs);
    if (catch err = f) return err~;  // re-raise a caught fault with `~`
    return f * 2;                    // `f` is plain `int` here
}

fn void main()
{
    int? a = first({ 3, 4 });
    int? b = first({ 5 });
    if (try a && try b && a < b)     // chain with &&; `||` is not allowed
    {
        io::printfn("sum=%d", a + b);
    }
    io::printfn("dbl=%d", doubled_first({ 21 })!!);
    io::printfn("ok=%s", @ok(first({})));
    fault f = @catch(first({}));     // fault value; `{}`/false when there was a result
    if (f == EMPTY) io::printn("is EMPTY");
}
// expect: sum=8
// expect: dbl=42
// expect: ok=false
// expect: is EMPTY
