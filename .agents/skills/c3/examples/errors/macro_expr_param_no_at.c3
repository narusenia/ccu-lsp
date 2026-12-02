// Wrong habit (C #define): a macro taking #expr params without the @ name prefix.
// Correct: macro @twice(#expr) { ... }  called as @twice(x)
// error: Expression parameters are not allowed in function-like macros. Prefix the macro name with '@'.
macro twice(#expr) { #expr; #expr; }
