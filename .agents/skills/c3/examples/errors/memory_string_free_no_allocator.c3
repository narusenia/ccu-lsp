// Wrong habit: s.free() as if the string remembered its allocator. String.free takes the allocator: s.free(mem), or plain free(s).
// error: This call expected a parameter of type 'Allocator', did you forget it?
fn void use() { String s = "a".concat(mem, "b"); s.free(); }
