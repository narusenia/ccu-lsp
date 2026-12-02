// `excuse` declares faults: single-line list or `{ ... }` block. `faultdef` is the older name; it still compiles in 0.8.x (no block form).
import std::io;

excuse NOT_READY;
faultdef LEGACY;               // older spelling, still accepted
excuse
{
    TIMED_OUT,
    REFUSED,
}

fn void? connect(int attempt)
{
    switch (attempt)
    {
        case 0: return NOT_READY~;
        case 1: return TIMED_OUT~;
        case 2: return REFUSED~;
    }
}

fn void main()
{
    for (int i = 0; i < 4; i++)
    {
        if (catch err = connect(i))
        {
            switch (err)            // faults can be switched on and compared with ==
            {
                case TIMED_OUT: io::printn("retry");
                default: io::printfn("fail %s", err);
            }
            continue;
        }
        io::printn("connected");
    }
}
// expect: fail excuse_keyword::NOT_READY
// expect: retry
// expect: connected
