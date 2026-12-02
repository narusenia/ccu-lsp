// Wrong habit (Go fmt.Sprintf / Rust format!): allocating functions take the Allocator first. Use string::format(mem, ...) or string::tformat(...).
// error: You cannot cast 'String' to 'Allocator'.
fn void use() { String s = string::format("%d", 1); }
