Write a C3 program (c3c 0.8.x) in a single file `main.c3` in your output directory.

Write a function `parse_port` that takes a `String` and returns an `int` optional (C3's error handling, not a status code or out-parameter). It fails with a fault named `NOT_A_NUMBER` when the string is not a decimal integer, and with a fault named `OUT_OF_RANGE` when the number is not in 1..65535.

In `main`, call it for "8080", "abc" and "70000" in that order and print one line each:

```
ok 8080
error NOT_A_NUMBER
error OUT_OF_RANGE
```

Decide the printed fault name by comparing the caught fault with your faults (do not rely on how faults format themselves).

You may use `c3c` to compile and test it.
