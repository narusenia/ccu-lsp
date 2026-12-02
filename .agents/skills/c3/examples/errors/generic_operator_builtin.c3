// Overloads are only for user-defined types (struct, union, typedef, ...), not int etc.
// error: Only user-defined types may have overloads.
fn int int.plus(self, int o) @operator(+) => self + o;
