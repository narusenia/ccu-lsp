Write a C3 program (c3c 0.8.x) in a single file `main.c3` in your output directory.

Define ONE generic function that returns the sum of all elements of a `List` from the standard library (`std::collections::list`), working for any numeric element type. Do not write separate functions per type.

In `main`, build a `List` of `int` with 1, 2, 3, 4, 5 and a `List` of `double` with 1.5 and 2.25, free both lists when done, and print exactly:

```
15
3.75
```

You may use `c3c` to compile and test it.
