// Wrong habit (C++): template <typename T>. Correct: fn Type max(Type a, Type b) <Type> => ...;
// error: A type name was expected, but this looks a variable or function name
template <typename T> T max(T a, T b) { return a > b ? a : b; }
