// Wrong habit (C): `typedef int MyInt;`. Use `alias MyInt = int;` (or `typedef MyInt = int;` for a distinct type).
// error: Names of distinct types must start with an uppercase letter.
typedef int MyInt;
