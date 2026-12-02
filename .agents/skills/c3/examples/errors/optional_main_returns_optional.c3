// Wrong habit (Rust fn main() -> Result): main cannot return an Optional. Handle errors inside main.
// error: The return type of 'main' cannot be an optional.
fn int? main() { return 0; }
