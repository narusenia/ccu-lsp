# c3c CLI, projects, libraries, tests

Scope: the `c3c` command line, `project.json`, libraries (`.c3l`), tests/benchmarks, C interop linking, scripts.
Verified with c3c 0.8.6.

## Rules

- `c3c --help` (`-hh` for all options) is the source of truth. Do not guess flags.
- Inside a project dir use `build` / `run` / `test`. Outside a project use `compile*` with file names.
- Program args go after `--`: `c3c run -- a b`, `c3c compile-run x.c3 -- a b`. Without `--`, extra words are parsed as source files (`'x' is invalid`).
- Output names: `c3c compile foo.c3` writes `./foo` (plus `foo.dSYM` on macOS); `-o name` overrides.
- Output dir in projects: `output` key. `c3c init` sets `"output": "build"`; a `project.json` without it writes to `out/`.
- On macOS, link output may show `warning: could not parse binary Swift module ... malformed bitstream`. Harmless; the build succeeds.

## Commands

| Command | Use |
|---|---|
| `c3c init <name>` | New project dir (layout below). `--template exe\|static-lib\|dynamic-lib` |
| `c3c init-lib <name>` | New unpacked library dir `<name>.c3l/` with `manifest.json`, `linked-libs/<target>/` |
| `c3c build [target]` | Build a project target |
| `c3c run [target] [-- args]` | Build then run |
| `c3c test [target]` | Build `sources` + `test-sources` as a test runner and run all `@test` fns |
| `c3c benchmark [target]` | Same for `@benchmark` fns |
| `c3c clean` / `clean-run` / `dist` | Remove build files / clean then run / clean release build |
| `c3c compile a.c3 b.c3` | No project: compile + link an executable |
| `c3c compile-run a.c3 [-- args]` | No project: compile and run |
| `c3c compile-only a.c3` | Objects only, no link (`./obj/<target>/*.o`) |
| `c3c compile-test a.c3` / `compile-benchmark a.c3` | No project: run `@test` / `@benchmark` fns |
| `c3c static-lib` / `dynamic-lib` / `source-lib` files... | No project: build a library (`source-lib -o name` → `name.c3l`) |
| `c3c project view` | Print the resolved project config |
| `c3c fetch <ns>/<name>[@ver]`, `fetch-list`, `fetch-info` | 0.8.6 library repository (network) |
| `c3c project fetch [lib...]` | List missing project deps / fetch the named ones |
| `c3c --list-project-properties` | All valid `project.json` keys |
| `c3c --list-manifest-properties` | All valid library `manifest.json` keys |

## Check-only and diagnostics

- `-C`: lex, parse, type-check; no codegen. Exit 1 on error. Fast check for agents: `c3c compile -C file.c3`.
- Only the first error is reported; fix and rerun.
- `--lsp`: machine-readable diagnostics on **stderr**, stops after semantic analysis (implies no codegen). Exit code is 0 even when errors exist; read the last line. Each line has a literal `> ` prefix:

```text
> BEGINLSP
> LSPERR|error|"/abs/path/e.c3"|2|18|"'io::println' could not be found, did you perhaps want 'io::printfn' or 'io::printn'?"
> ENDLSP-ERROR
```

  Format: `> LSPERR|<error|warn|note>|"<abs path>"|<line>|<col>|"<message>"`, 1-based. Final line `> ENDLSP-OK` or `> ENDLSP-ERROR`. Warnings (`--warn-unusedlocal=yes`, `--warn-deprecation=yes`) also appear, including ones inside the stdlib.
  (Captured from `examples/errors/stdlib_println.c3`.)
- `-P`: prints a declaration summary as JSON (`modules`, `types`, `functions` with `name`/`rtype`/`params`, `macros`, `globals`, `constants`), not a full AST. In 0.8.6 on macOS it segfaults (exit 139, truncated JSON) once the stdlib is loaded; `--use-stdlib=no` works but then `import std::...` fails.
- `-E`: lex only.

## Optimization and safety

- `-O0` (default, safe, debug), `-O1` (safe, optimized). `-O2`..`-O5`, `-Os`, `-Oz` are **unsafe**: bounds/null/contract checks removed.
- Safe mode panics with a message and backtrace, e.g. `ERROR: 'Array index out of bounds (array had size 3, index was 6)'`. In `-O2` the same code silently runs.
- Override per build: `--safe=yes|no`, `--panic-msg=no`, `--show-backtrace=no`. In `project.json`: `"opt": "O0"`, `"safe": true`.

## Project layout (`c3c init myproj`)

```text
myproj/
  project.json  README.md  LICENSE  .gitignore
  src/main.c3   build/  docs/  lib/  resources/  scripts/  test/
```

`src/main.c3` declares `module myproj;` and `fn int main(String[] args)`. Working template: `templates/project/` (verified with `c3c run -- c3` and `c3c test`).

## project.json

JSON with `//` comments and trailing commas allowed. Key fields (verify any other key with `c3c --list-project-properties`):

```json
{
  "langrev": "1",
  "sources": [ "src/**" ],
  "test-sources": [ "test/**" ],
  "c-sources": [ "csrc/**" ],
  "dependency-search-paths": [ "lib" ],
  "dependencies": [ ],
  "output": "build",
  "targets": {
    "greeter": { "type": "executable" }
  },
  "opt": "O0"
}
```
(Excerpt of `templates/project/project.json`.)

- `sources` / `test-sources`: globs; `**` is recursive. Tests live in `test-sources`, compiled only by `c3c test`.
- `targets.<name>.type`: `executable`, `static-lib`, `dynamic-lib`, `source-lib`, `test`, `benchmark`, `object-files`, `prepare`.
- Per-target keys add to global ones; `*-override` keys replace them (`sources-override`, `dependencies-override`, ...).
- `depends-on: ["other_target"]` builds other targets first (0.8.6). `${NAME}` expands environment variables in strings.
- C linking: `linked-libraries: ["z"]`, `linker-search-paths`, `link-args`. CLI equivalents: `-l z`, `-L dir`, `-z arg`.
- Feature flags: `features` (project) / `-D NAME` (CLI).

## Libraries (.c3l)

- A `.c3l` is a zip, or an unpacked directory named `<name>.c3l/`, holding `manifest.json`, sources, and `linked-libs/<target>/` binaries.
- Use one: put it in a `dependency-search-paths` dir and add its `provides` name to `dependencies`. Without a project: `c3c compile-run --libdir dir --lib name main.c3`.
- Make one from source (0.8.6): target `"type": "source-lib"` → `c3c build` writes `<output>/<name>.c3l` with a generated manifest (`provides`, `version`, `langrev`, `sources`). Or `c3c source-lib a.c3 -o name`. `--no-compress` / `"compress": false` gives a directory.
- A manifest without `targets` works on every platform.
- Fetch (0.8.6, needs libcurl + network; not run here): `c3c fetch c3lang/sqlite3@1.0.0`. Inside a project it installs into the first `dependency-search-paths` dir and adds the name to `dependencies`. Entries may be `[<url>:]<ns>/<name>[@<ver>][:<sha256>]`; the build uses only the name. `c3c project fetch` lists missing deps; it never fetches implicitly.
- `vendor-fetch <lib>` still exists in 0.8.6 but is superseded by `fetch`.

## Tests and benchmarks

```c3
fn void twice_works() @test
{
	assert(twice(2) == 4, "twice broken");
	test::eq(twice(3), 6);
}
```
(`examples/cli/unit_tests.c3`; module-wide form `module x_test @test;` in `templates/project/test/text_test.c3`.)

- `@test` fns: no params, return `void`. Put `@test` on the fn, or on the `module` line to mark all its fns.
- Use `assert(cond, "fmt", args)`, `test::eq(a, b)`, `test::@check(cond)`, `test::@error(expr, FAULT)`.
- Runner exits 1 on any failure. The test runner uses a tracking allocator: a test that leaks heap memory **fails** with `LEAKS DETECTED!` (disable with `--test-noleak`).
- Useful flags: `--test-filter <substr>`, `--test-show-output` (stdout is captured by default), `--test-quiet`.
- `@benchmark` fns run via `c3c benchmark` / `compile-benchmark`.

## Calling C

```c3
extern fn CInt abs(CInt x);               // from libc, linked by default
extern fn CInt puts(ZString s);
```
(`examples/cli/extern_c.c3`.)

- Declare C functions with `extern fn`; use C types (`CInt`, `CLong`, `CChar`, `ZString`, `void*`). A String literal converts to `ZString`; a runtime `String` needs `.zstr_tcopy()`.
- `import libc;` exposes prebound libc (`libc::printf`, `libc::atoi`...). Prefer stdlib equivalents.
- C sources in a project: `c-sources` (+ `c-include-dirs`, `cflags`). External libraries: `-l name` / `linked-libraries`. Forgetting them gives a linker error `Undefined symbols ... "_name"`.

## Scripts

Shebang lines are accepted:

```c3
#!/usr/bin/env -S c3c -q compile-run --run-once
```
(`examples/cli/script.c3`.)

- `chmod +x` and run `./script.c3`. Arguments need `--`: `./script.c3 -- a b`. `args[0]` is the binary path.
- `--run-once` deletes the binary after running; on macOS a `.dSYM` dir is still left behind.

## Docs vs compiler

- Docs say `c3c test` runs tests found in `sources`; c3c 0.8.6 also compiles `test-sources` (the `c3c init` default `test/**`).
- Docs' sample `project.json` uses `"output": "../build"`; `c3c init` writes `"output": "build"`, and the default without the key is `out/`.
