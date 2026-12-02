// Doc contracts live in `<* ... *>` directly before the function. One tag per line.
import std::io;

<*
 Integer percentage.

 @param part : "numerator"
 @param whole : "denominator, must be positive"
 @require whole > 0 : "whole must be positive"
 @require [part] part >= 0 && part <= whole
 @ensure return >= 0 && return <= 100
 @return "part as a percentage of whole"
*>
fn int percent(int part, int whole)
{
    return part * 100 / whole;
}

fn void main()
{
    io::printfn("%d%%", percent(1, 4));
}
// expect: 25%
