// Wrong habit (Rust/Zig block expression): @pool is a statement-like macro, it yields no value. Compute inside, copy out with a non-temp allocator.
// error: cannot implicitly be converted to 'void'
fn void use() { String q = @pool() { return "x".tconcat("y"); }; }
