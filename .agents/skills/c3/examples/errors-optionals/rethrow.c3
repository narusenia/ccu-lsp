// `!` rethrows: on empty, return the excuse from the enclosing (optional-returning) function.
import std::io;

excuse BAD_DIGIT;

fn int? digit(char c)
{
    if (c < '0' || c > '9') return BAD_DIGIT~;
    return c - '0';
}

fn int? two_digits(String s)
{
    int hi = digit(s[0])!;           // unwraps to `int`, or returns BAD_DIGIT~
    int lo = digit(s[1])!;
    return hi * 10 + lo;
}

fn void? must_be_digit(char c)       // `void?`: success or an excuse, no value
{
    digit(c)!;
}

fn void main()
{
    io::printfn("%d", two_digits("42")!!);
    if (catch err = two_digits("4x")) io::printfn("caught %s", err);
    if (catch err = must_be_digit('z')) io::printfn("void? %s", err);
}
// expect: 42
// expect: caught rethrow::BAD_DIGIT
// expect: void? rethrow::BAD_DIGIT
