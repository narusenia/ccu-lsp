// @return? documents which excuses a function may return; @pure forbids touching globals.
import std::io;

excuse DIV_BY_ZERO;

<*
 @return? DIV_BY_ZERO
 @pure
*>
fn int? safe_div(int a, int b)
{
    if (b == 0) return DIV_BY_ZERO~;
    return a / b;
}

fn void main()
{
    io::printfn("%d", safe_div(9, 3)!!);
    io::printfn("%s", @catch(safe_div(1, 0)));
}
// expect: 3
// expect: optional_contract::DIV_BY_ZERO
