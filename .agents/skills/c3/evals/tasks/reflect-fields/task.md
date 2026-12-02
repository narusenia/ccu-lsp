Write a C3 program (c3c 0.8.x) in a single file `main.c3` in your output directory.

Write one macro `print_fields(value)` that prints every field of any struct value as `name = value`, one per line, in declaration order. It must use compile-time reflection over the struct's members and must not name any field. Use it on these two structs:

```c3
struct Config { int port; bool verbose; String name; }
struct Point { int x; int y; }
```

In `main`, print `Config { 8080, true, "csq" }` and then `Point { 1, 2 }`:

```
port = 8080
verbose = true
name = csq
x = 1
y = 2
```

You may use `c3c` to compile and test it.
