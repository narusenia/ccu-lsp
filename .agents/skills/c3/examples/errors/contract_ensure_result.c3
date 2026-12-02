// Wrong habit (Eiffel/Dafny/Ada 'result'): postconditions name the return value `return`.
// error: 'result' could not be found
<* @ensure result >= 0 *>
fn int absval(int x) => x < 0 ? -x : x;
