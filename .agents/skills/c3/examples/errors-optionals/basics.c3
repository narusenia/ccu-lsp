// Optionals: declare faults, return an excuse with `~`, handle with `??`, `!!`, if-catch, if-try.
import std::io;

excuse NEGATIVE, TOO_BIG;       // fault constants (older name: faultdef)

fn int? parse_age(int raw)
{
    if (raw < 0) return NEGATIVE~;   // `~` turns a fault into an empty Optional
    if (raw > 150) return TOO_BIG~;
    return raw;                      // plain value = Optional with a result
}

fn void main()
{
    int a = parse_age(-1) ?? 0;              // default on empty
    io::printfn("a=%d", a);
    int b = parse_age(42)!!;                 // panic if empty
    io::printfn("b=%d", b);

    int? c = parse_age(200);
    if (catch err = c)                       // read the excuse
    {
        io::printfn("err=%s", err);
    }
    if (try v = parse_age(7))                // bind the result
    {
        io::printfn("v=%d", v);
    }
}
// expect: a=0
// expect: b=42
// expect: err=basics::TOO_BIG
// expect: v=7
