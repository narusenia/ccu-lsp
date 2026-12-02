Write a C3 program (c3c 0.8.x) in a single file `main.c3` in your output directory.

Write a function `join` that takes a slice of `String` and a separator `String` and returns a new `String` allocated with the temporary allocator. In `main`, inside a temporary-allocator scope, join `{"alpha", "beta", "gamma"}` with "-" and print the result:

```
alpha-beta-gamma
```

Nothing may be allocated with the heap allocator.

You may use `c3c` to compile and test it.
