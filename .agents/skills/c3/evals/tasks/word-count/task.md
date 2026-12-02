Write a C3 program (c3c 0.8.x) in a single file `main.c3` in your output directory.

Count the words of the string "the cat and the dog and the bird" using a `HashMap` from the standard library (`std::collections::map`), split on single spaces. Print each distinct word and its count as `word count`, one per line, sorted alphabetically by word, and free everything you allocate:

```
and 2
bird 1
cat 1
dog 1
the 3
```

You may use `c3c` to compile and test it.
