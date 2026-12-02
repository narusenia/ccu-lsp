// Wrong habit (Rust): trait. C3 uses `interface` + @dynamic methods (runtime dispatch only).
// Correct: interface Shape { fn double area(); }
// error: A type name was expected, but this looks a variable or function name
trait Shape { fn double area(); }
