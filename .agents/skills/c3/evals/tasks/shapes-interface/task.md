Write a C3 program (c3c 0.8.x) in a single file `main.c3` in your output directory.

Define an interface `Shape` with a method `area` returning `double`. Implement it for two structs, `Circle` (field `r`) and `Rect` (fields `w`, `h`), using pi = 3.0 for simplicity. In `main`, put one Circle with r = 2 and one Rect with w = 3, h = 4 into a single array or list of the interface type, loop over it, and print the total area with two decimals:

```
24.00
```

You may use `c3c` to compile and test it.
