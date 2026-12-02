Create a C3 project (c3c 0.8.x) in your output directory that builds with `c3c build` from that directory.

- The executable target is named `greeter`
- Two modules in two files under `src/`: module `greeter` with `main`, and module `greeter::util` with a function `greeting` that takes a name and returns a `String`
- `main` prints the result of `greeting("c3")`:

```
hello, c3
```

You may use `c3c` to build and test it. Leave the build output out of the result if you can (`build/` and `out/` are removed and rebuilt).
