Write a C3 program (c3c 0.8.x) in a single file `main.c3` in your output directory.

- A `bitstruct Perms` backed by a `char`, with `bool` fields `read` at bit 2, `write` at bit 1 and `exec` at bit 0 (Unix permission order).
- A function `Perms perms_from_mode(int mode)` that converts a mode `0..7` to `Perms`. Its precondition `0 <= mode <= 7` must be a C3 contract checked by the compiler and runtime, not a manual `if`.
- `main` parses its first command-line argument as an `int`, converts it with `perms_from_mode`, and prints `rwx`-style flags (`-` for a cleared bit) followed by the `Perms` value cast back to its backing type.

```
$ ./main 6
rw- 6
$ ./main 1
--x 1
```

With an out-of-range argument such as `9` the contract must stop the program with a non-zero exit code (in the default build).

You may use `c3c` to compile and test it.
