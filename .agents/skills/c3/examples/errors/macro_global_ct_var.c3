// Mutable $-variables are not allowed at the top level. Use `const`.
// Correct: const int COUNTER = 0;
// error: Expected the start of a global declaration here.
var $counter = 0;
