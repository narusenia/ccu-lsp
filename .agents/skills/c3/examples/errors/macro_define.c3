// Wrong habit (C): #define. Use `macro`, `const` or `alias`.
// Correct: macro square(x) => x * x;
// error: Expected the start of a global declaration here.
#define SQUARE(x) ((x) * (x))
