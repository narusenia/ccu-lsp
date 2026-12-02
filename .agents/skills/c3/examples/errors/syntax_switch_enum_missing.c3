// Wrong habit (C): switch on an enum silently ignoring a value. Handle all or add default.
// error: Enum value GREEN was not handled in the switch
enum Color { RED, GREEN }
fn int f(Color c) { switch (c) { case RED: return 1; } }
