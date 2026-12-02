// Wrong habit: s.concat(other) with no allocator. Use s.concat(mem, other) (free later) or s.tconcat(other) (temp).
// error: You cannot cast 'String' to 'Allocator'.
fn void use() { String s = "a".concat("b"); }
