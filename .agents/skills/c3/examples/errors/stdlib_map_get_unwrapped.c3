// Wrong habit: treating HashMap.get / [] as returning the value. It returns Value? (optional): unwrap with !!, !, ?? or catch.
// error: It is not possible to cast from 'int?' to 'int'.
import std::collections::map;
fn void main() { HashMap{String, int} m; int x = m.get("a"); }
