// defer runs on every exit (LIFO); `defer catch` only on an empty-Optional exit, `defer try` only on success.
import std::io;

excuse FAILED;

fn void? step(bool fail)
{
    defer io::printn("defer always");
    defer try io::printn("defer try");
    defer (catch err) io::printfn("defer catch %s", err);
    if (fail) return FAILED~;
}

fn void main()
{
    (void)step(false);
    (void)step(true);
}
// expect: defer try
// expect: defer catch defer_variants::FAILED
// expect: defer always
