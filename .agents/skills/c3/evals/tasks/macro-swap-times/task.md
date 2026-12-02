Write a C3 program (c3c 0.8.x) in a single file `main.c3` in your output directory.

- A macro `swap` that takes two assignable expressions (not pointers, not values) and swaps their contents, so that `swap(arr[k], arr[2])` works on an array element.
- A macro `times` that takes a count and a trailing body with one `int` parameter, and runs the body once per index `0 .. count-1`.

Use the macro naming and call syntax C3 requires for these kinds of macros. In `main`, with `int[3] arr = { 1, 2, 3 }` and `int k = 0`, swap `arr[k]` and `arr[2]` and print the array; then use `times` with count 3 to print `tick <i>`:

```
3 2 1
tick 0
tick 1
tick 2
```

You may use `c3c` to compile and test it.
