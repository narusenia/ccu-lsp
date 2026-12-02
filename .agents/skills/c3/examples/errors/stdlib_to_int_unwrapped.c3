// Wrong habit: "5".to_int() as if it returned int (or used atoi/parseInt). It returns int?.
// error: It is not possible to cast from 'int?' to 'int'.
import std::io;
fn void main() { int x = "5".to_int(); }
