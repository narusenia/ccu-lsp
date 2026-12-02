// Surprise: generics in one module with the SAME parameter name form one group and share
// contracts. Cell{double} fails because of Counter's @require.
// Correct: give unrelated generics different parameter names (struct Cell <Elem>).
// error: Integer types only
<* @require Type::kind == SIGNED_INT : "Integer types only" *>
struct Counter <Type> { Type n; }
struct Cell <Type> { Type v; }
fn void main() { Cell{double} c; }
