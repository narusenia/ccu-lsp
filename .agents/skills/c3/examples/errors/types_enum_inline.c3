// Wrong habit (0.7 code): `enum E : inline int`. Removed in 0.8.
// error: An enum cannot have 'inline' on its underlying type.
enum Color : inline int { RED }
