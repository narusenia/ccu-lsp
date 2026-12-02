// Trailing-body macros need an @ name too.
// Correct: macro @loop(; @body()) { @body(); }
// error: Names of macros with a trailing body must start with '@'.
macro loop(; @body()) { @body(); }
