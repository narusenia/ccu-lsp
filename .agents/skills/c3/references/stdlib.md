# Commonly used standard library

Scope: io, strings, collections, files/paths, process, json, threads, time, math. Signatures copied from `lib/std` of the installed compiler.
Verified with c3c 0.8.6.

## Rules

- Never invent an API. If unsure, grep the stdlib: `grep -rn "fn .*NAME" $(dirname $(readlink -f $(which c3c)))/../lib/std` (mise: `~/.local/share/mise/installs/github-c3lang-c3c/0.8.6/lib/std`).
- Call free functions with the **last module segment** as prefix: `io::printn`, `file::load`, `path::ls`, `process::spawn`, `json::tparse`. Methods are called on values: `s.split(...)`, `list.push(x)`.
- `import std::io;` also makes `io::file`, `io::path` reachable as `file::`, `path::` (imports are recursive).
- Anything that allocates takes an `Allocator` as the **first** parameter: `mem` (heap, free it) or `tmem` (temp arena). Most have a `t`-prefixed twin that uses `tmem`: `split`/`tsplit`, `format`/`tformat`, `copy`/`tcopy`, `concat`/`tconcat`, `readline`/`treadline`, `load`/`load_temp`. Free heap results with the same allocator. Temp memory is released by the enclosing `@pool() { ... };` (and at program exit). Details: `memory-allocators.md`.
- Fallible calls return `T?` (optional). Unwrap with `!` (rethrow, inside a `fn ...?`), `!!` (panic), `?? default`, `if (try x = f())`, `if (catch err = f())`. A not-found lookup returns the fault `NOT_FOUND` (prints as `builtin::NOT_FOUND`).
- Passing an optional into a call (e.g. `io::printfn("%d", opt)`) makes the call optional: error `The result of this call is optional due to its argument(s).` Unwrap first.
- Lengths and indexes are `sz` (signed, pointer-sized). `.len` is a field on slices/Strings; collections use `.len()`.
- Fault names in 0.8.x are declared with `excuse` (not `faultdef`), flag sets with `constset`.

## std::io — printing

```c3
io::print("no newline|");
io::printn("with newline");
io::printfn("n=%d s=%s f=%.2f hex=%x", 42, "x", 3.14159, 255);
```
(`examples/stdlib/io_print.c3`)

- `macro void print(x)`, `macro void printn(x = "")`, `fn sz? printf(String format, args...)`, `fn sz? printfn(String format, args...)`; stderr: `eprint`, `eprintn`, `eprintf`, `eprintfn`. To a stream: `fn sz? fprintfn(OutStream out, String format, args...)`.
- There is no `println`, `puts` or `format!`. `printf`/`printfn` are `@maydiscard`: no need to handle the result.
- `%s` prints any value (ints, slices, structs, Lists, Maps, faults, JSON Objects). `%d %x %c %f %.2f %5d` as in C. Verbs are checked at compile time: `%d` with a String is an error.
- `io::printn(3.75)` prints `3.750000` (floats default to 6 decimals).

## std::io — reading lines

```c3
String? line = io::treadline();     // defaults to io::stdin()
```
(`examples/stdlib/stdin_readline.c3`)

- `macro String? readline(Allocator allocator, stream = io::stdin(), sz limit = 0)`, `macro String? treadline(stream = io::stdin(), sz limit = 0)`. Pass `&file` to read from a `File`.
- End of input is the fault `io::EOF`. Loop with `while (try line = io::treadline(&f))`.
- In a long loop wrap each iteration in `@pool() { ... };` so temp lines are released.

## String, ZString, DString (std::core, no import needed)

```c3
String[] parts = s.tsplit(",");                     // temp allocator, no free
String[] p2 = s.split(mem, ",", skip_empty: true);  // heap: free the array
defer free(p2);                                     // parts are views into s
int n = "123".to_int()!!;                           // to_int returns int?
String f = string::format(mem, "%s/%d", "dir", 3);  // heap: free with same allocator
defer f.free(mem);
```
(`examples/stdlib/strings.c3`)

- `String` is `char[]` (not NUL-terminated); `ZString` is `char*` for C. `"..."` literals convert to both.
- Queries: `fn bool String.contains(s, String substr)`, `starts_with(self, String prefix)`, `ends_with(self, String suffix)`, `fn sz? String.index_of(self, String substr)`, `fn String String.trim(self, String to_trim = " \n\t\r\f\v")`, `strip_prefix`, `strip_suffix` (views, no allocation).
- Split: `fn String[] String.split(self, Allocator allocator, String delimiter, sz max = 0, bool skip_empty = false)`; `tsplit(s, String delimiter, ...)`. Only the array is allocated; elements point into the source.
- Parse: `fn int? String.to_int(self, int base = 10)` (also `to_long`, `to_uint`, `to_double`, `to_float`...). Faults: `string::MALFORMED_INTEGER`, `INTEGER_OVERFLOW`, `EMPTY_STRING`...
- Build: `fn String format(Allocator allocator, String fmt, args...)`, `fn String tformat(String fmt, args...)`, `fn String String.concat(self, Allocator allocator, String s2)`, `tconcat`, `fn String join(Allocator allocator, String[] s, String joiner)`, `fn String String.replace(self, Allocator allocator, String needle, String new_str)`.
- Copy/free: `fn String String.copy(self, Allocator allocator)`, `tcopy()`, `fn void String.free(&self, Allocator allocator)`, `fn ZString String.zstr_copy(self, Allocator allocator)`, `zstr_tcopy()`, `fn String ZString.str_view(self)`.
- No `+` on strings. No `.len()` on String. No `to_string()` on ints: use `string::tformat("%d", n)`.
- `DString` (string builder): `ds.init(mem)` or `ds.tinit()`, `append(value)`, `appendf(fmt, args...)`, `append_char(c)`, `str_view()`, `copy_str(alloc)`, `free()`. `dstring::temp(s)` / `dstring::new(alloc, s)` create one.

## std::collections — List, HashMap

```c3
List{int} nums;                 // zero value works but allocates from tmem; init(mem) for long-lived
defer nums.free();
nums.push(3);
HashMap{String, int} ages;
ages.init(mem);                 // required for long-lived maps: a zero value uses tmem
defer ages.free();
ages["bob"] = 42;               // same as ages.set("bob", 42)
int zed = ages.get("zed") ?? 0;
```
(`examples/stdlib/collections.c3`)

- Imports: `std::collections::list`, `std::collections::map`. Generic args use braces: `List{int}`, `HashMap{String, int}` (not `<>`).
- List: `fn List* List.init(&self, Allocator allocator, sz initial_capacity = 16)`, `tinit(...)`, `push(Type)`, `push_all(Type[])`, `fn Type? List.pop(&self)`, `first()`/`last()` (optional), `get(sz)`, `list[i]`, `len()`, `is_empty()`, `remove_at(sz)`, `contains(Type)`, `array_view()`, `free()`.
- HashMap: `fn HashMap* HashMap.init(&self, Allocator allocator, sz capacity = ..., float load_factor = ...)`, `fn bool HashMap.set(&map, Key key, Value value)`, `fn Value? HashMap.get(&map, Key key)` (also `map[key]`, optional), `has_key`, `remove`, `len`, `keys(alloc)`/`tkeys()`, `values(alloc)`/`tvalues()`, `free()`.
- Iterate: `foreach (i, x : list)`, `foreach (&x : list)` by reference; maps: `foreach (e : map.iter())` (`e.key`, `e.value`), `map.@each(; Key k, Value v) { ... };`, `foreach (k : map.tkeys())`.
- A zero-value `List`/`HashMap` picks the **temp allocator** on first insert: data vanishes at the end of the enclosing `@pool` (a later access segfaults). Call `init(mem)` for anything that outlives a request, such as globals or struct fields.
- After `HashMap.free()` the map keeps its allocator but has no table: reset it with `map = {};` before reuse.
- Ownership: String keys are copied into the map's allocator; values are not. `free()` releases the container only, not heap objects you stored.
- `keys(alloc)` copies each String key again: free every key and then the array (`foreach (k : keys) k.free(mem); free(keys);`), or use `tkeys()` inside `@pool`.
- Others: `OrderedMap` (was `LinkedHashMap`), `HashSet`, `Deque`, `PriorityQueue`, `LinkedList`, `FixedList`.

## std::io::file and std::io::path

```c3
Path p = dir.tappend("a.txt")!;            // Path is an inline String: pass it directly
file::save(p, "line one\nline two\n")!;
char[] data = file::load(mem, p)!;         // whole file, heap
File f = file::open(p, "rb")!;
defer (void)f.close();
```
(`examples/stdlib/files.c3`, which creates and removes its own temp dir)

- file: `fn File? open(String filename, String mode)` (C modes `"r" "rb" "w" "a"`), `fn char[]? load(Allocator allocator, String filename)`, `fn char[]? load_temp(String filename)`, `fn void? save(String filename, char[] data)`, `fn bool exists(String file)`, `is_file`, `is_dir`, `fn void? delete(String filename)`.
- File methods: `read(char[])`, `write(char[])`, `read_byte()`, `seek(...)`, `size()`, `flush()`, `close()`. Write formatted text with `io::fprintfn(&f, ...)`.
- path: `fn Path? new(Allocator allocator, String path)`, `tnew(String)`, `fn Path? temp_directory(Allocator allocator)`, `cwd(alloc)`/`tcwd()`, `p.append(alloc, parts...)`/`p.tappend(parts...)`, `basename()`, `dirname()`, `extension()` (optional), `parent()` (optional).
- Directories: `macro bool? mkdir(path, bool recursive = false, ...)`, `macro bool? rmdir(path)`, `fn void? rmtree(Path path)`, `fn bool exists(Path path)`, `fn bool is_dir(Path path)`.
- Walk: `fn PathList? ls(Allocator allocator, Path dir, bool no_dirs = false, bool no_symlinks = false, String mask = "", bool recursive = false, bool relative = true, Path rebase = (Path)"")` returns `List{Path}`, relative to `dir` by default. Callback style: `fn bool? traverse(Path path, TraverseCallback callback, any data)` (return true to stop).
- No `read_all`, `read_to_string`, `readFile`, `os.listdir`.

## std::os::process

```c3
Process proc = process::spawn({ "sh", "-c", "echo out; exit 3" })!!;
defer proc.destroy();
int code = proc.join()!!;
sz n = proc.read_stdout(&buf[0], buf.len)!!;
```
(`examples/stdlib/process.c3`)

- `fn Process? spawn(String[] command_line, SpawnOptions options = {}, String[] environment = {}, ...)`, `fn CInt? Process.join(&self)` (exit code), `fn sz? Process.read_stdout(&self, char* buffer, sz size)`, `read_stderr`, `write_stdin(char[])`, `is_running()`, `terminate()`, `destroy()`.
- Shortcuts: `fn int? run(String[] command_line, SpawnOptions options = {}, ...)`, `fn String? run_capture_stdout(char[] buffer, String[] command_line, ...)` (result is a view into `buffer`).
- `SpawnOptions` flags combine with `|`: `INHERIT_STDIO`, `INHERIT_ENV`, `STDERR_TO_STDOUT`, `NO_PATH_SEARCH`, `ASYNC_OUTPUT`. The command is an argv array, not a shell string; use `{ "sh", "-c", "..." }` for shell syntax.
- Output is captured into pipes by default. Read it before `join()` if the child may write more than a pipe buffer, or it blocks.

## std::encoding::json

```c3
Object* root = json::tparse(`{"name":"c3","tags":["a","b"],"n":3,"ok":true}`)!!;
io::printfn("name=%s n=%d ok=%s", root.get_string("name")!!, root.get_int("n")!!, root.get_bool("ok")!!);
```
(`examples/stdlib/json.c3`)

- `fn Object*? parse(Allocator allocator, String s, JsonFlavor flavor = JSONC)`, `fn Object*? tparse(String s, ...)`; from a stream `load(alloc, InStream)` / `tload`. (`temp_load` is deprecated.) Default flavor accepts comments; pass `JSON` for strict.
- `Object` (`std::collections::object`): `get(String key)` → `Object*?`, `get_string(key)`, `get_int(key)`, `get_bool(key)`, `get_float(key)` (all optional), arrays: `get_len()`, `get_at(sz)`, `get_string_at(sz)`; `has_key`, `is_map`, `is_array`, `is_string`...
- Build: `object::new_obj(mem)`, `object::new_array(mem)`, `o.set("k", value)`, `o.push(value)`. `io::printfn("%s", obj)` serializes to JSON. Free a heap tree with `root.free()`.
- Faults: `json::UNEXPECTED_CHARACTER`, `INVALID_ESCAPE_SEQUENCE`, `INVALID_NUMBER`, `MAX_DEPTH_REACHED`; missing key: `NOT_FOUND`.

## std::thread

```c3
Thread[4] ts;
foreach (&t : ts) t.create(&worker, &n)!!;
foreach (t : ts) t.join()!!;
BufferedChannel{int}* ch = channel::create_buffered(mem, 4)!!;
defer ch.destroy();
```
(`examples/stdlib/threads.c3`)

- Module is `std::thread` (the directory is `threads/`). Channels: `import std::thread::channel;`.
- `alias ThreadFn = fn int(void* arg);` — thread fns take `void*`, return `int`. `macro void? Thread.create(&thread, ThreadFn thread_fn, void* arg, ThreadSettings settings = {})`, `macro int? Thread.join(thread)`, `detach()`. Lambdas work: `t.create(fn int(void* a) { return 0; }, null)!!;`.
- `Mutex`: `init()` (optional), `lock()`, `unlock()`, `try_lock()`, `destroy()`; scope form `m.@in_lock() { ... };`. Also `RecursiveMutex`, `ConditionVariable`, `OnceFlag`.
- Channels: `fn BufferedChannel*? create_buffered(Allocator allocator, sz size = 1)`, `create_unbuffered(alloc)`, `push(val)`, `pop()` (optional; fails after `close()` once drained), `try_push`, `try_pop`, `close()`, `destroy()`.
- Sleep: `thread::sleep_ms(long ms)`, `thread::sleep(Duration)`. `ThreadPool`/`FixedThreadPool` are deprecated.

## std::sort

- `import std::sort;` then `quicksort(slice);` (a `@builtin` macro: no `sort::` prefix needed). Signature: `macro void quicksort(list, cmp = ..., context = ...)`.
- Custom order: pass a comparator returning `int`: `quicksort(words, fn int(String a, String b) => a.compare_to(b));`
- Example: `examples/stdlib/sorting.c3`

## std::time, std::math

```c3
Clock c = clock::now();                // monotonic, for measuring
NanoDuration d = c.mark();
io::printfn("%s %s %s %s %s", math::sqrt(16.0), math::max(3, 9), math::abs(-2), math::clamp(15, 0, 10), math::pow(2.0, 10));
```
(`examples/stdlib/time_math.c3`)

- `std::time::clock`: `fn Clock now()`, `fn NanoDuration Clock.mark(&self)` (elapsed, resets), `to_now()`. `NanoDuration.to_ms()`, `to_sec()`.
- `std::time`: `fn Time now()` (wall clock, microseconds), `time::sec(long)`, `time::ms(long)` → `Duration`; `Time + Duration`, `t.diff_sec(other)`.
- `std::math`: macros `abs`, `min`, `max`, `clamp`, `sqrt`, `pow`, `floor`, `ceil`, `round`, `sin`, `cos`; constants `math::PI`, `math::E`, `math::TAU`, `math::HALF_PI`, `math::QUARTER_PI`, `math::INV_PI`. Names changed during 0.7–0.8 (`DIV_PI`→`INV_PI`, `cotan`→`cot`, `muladd`→`mad`); grep `math/math.c3` before using a constant.
- Random: builtins `rand(int range)` (0..range-1), `rand_in_range(min, max)`, `rnd()` (double), `srand(seed)`; no prefix needed.

## Memory (std::core::mem)

- `mem` / `tmem` allocators, `mem::new(Type)`, `mem::new_array(Type, n)`, `free(ptr)`, `@pool() { ... };`. See `memory-allocators.md`.
- `c3c test` fails tests that leak heap memory; free what you allocate with `mem` or use `tmem`.

## Wrong habits (verified errors in `examples/errors/stdlib_*.c3`)

| Wrong | Right | c3c says |
|---|---|---|
| `io::println(x)` | `io::printn(x)` | `'io::println' could not be found` |
| `printf(...)` with no import | `import std::io;` + `io::printf` | `Did you mean the function 'printf' in module std::io?` |
| `atoi(s)` | `s.to_int()` | `Did you mean the function 'atoi' in module libc?` |
| `s.len()` | `s.len` | `This value cannot be invoked, did you accidentally add ()?` |
| `s.split(",")` | `s.tsplit(",")` / `s.split(mem, ",")` | `You cannot cast 'String' to 'Allocator'.` |
| `string::format("%d", 1)` | `string::tformat(...)` / `format(mem, ...)` | `You cannot cast 'String' to 'Allocator'.` |
| `List<int>` | `List{int}` | `You need to add explicit parentheses to clarify precedence.` |
| `int x = map.get(k);` | `map.get(k) ?? 0` / `!!` | `It is not possible to cast from 'int?' to 'int'.` |
| `int x = "5".to_int();` | `"5".to_int()!!` | `It is not possible to cast from 'int?' to 'int'.` |
| `printfn("%d", opt)` | unwrap first | `The result of this call is optional due to its argument(s).` |
| `printfn("%d", "str")` | `%s` | `Expected a number here, but it was a value of type 'String'.` |
| `file::read_all(p)` | `file::load(mem, p)` | `'read_all' could not be found in std::io::file.` |
| `import std::threads;` | `import std::thread;` | `No module named 'std::threads' could be found` |
| `io::readline()` | `io::treadline()` / `readline(mem)` | `'readline' expects 1-3 parameters, but none were provided.` |
| `s + "b"` | `s.tconcat("b")` | `Cannot do the addition 'String' + 'String'.` |
| `p.str_view()` on a Path | pass `p` | `There is no member or method 'str_view' on 'Path'` |
