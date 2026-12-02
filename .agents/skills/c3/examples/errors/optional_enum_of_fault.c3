// Wrong habit (Swift/Rust error enum): enum backed by fault. Faults are not enums; use excuse A, B;.
// error: The enum type must be an integer type not 'fault'.
enum MyErr : fault { BAD_INPUT }
