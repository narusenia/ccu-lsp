// assert (runtime, safe builds), $assert (compile time), unreachable() (panics in safe builds).
import std::io;

const int SLOTS = 4;
$assert SLOTS > 0 : "need at least one slot";

enum Dir { NORTH, SOUTH }

fn int sign(Dir d)
{
    switch (d)
    {
        case NORTH: return 1;
        case SOUTH: return -1;
    }
    unreachable("bad Dir");       // a call: needs parentheses
}

fn void main()
{
    int s = sign(SOUTH);
    assert(s == -1, "got %d", s);  // printf-style message
    io::printfn("s=%d", s);
}
// expect: s=-1
