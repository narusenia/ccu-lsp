// Wrong habit (Go/Zig errdefer): rethrowing from a defer. Defers cannot rethrow; use !! or if-catch inside, or (void).
// error: Rethrows are not allowed inside of defers.
excuse NEG;
fn int? parse(int x) { if (x < 0) return NEG~; return x; }
fn int? use() { defer parse(1)!; return 1; }
