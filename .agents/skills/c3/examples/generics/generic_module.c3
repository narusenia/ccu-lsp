// A generic module section: every declaration in it takes <Type>.
// expect: 6
// expect: 1
// expect: 3
module stack <Type>;
struct Stack
{
	Type[8] items;
	int len;
}
fn void Stack.push(&self, Type v) { self.items[self.len++] = v; }
fn Type Stack.pop(&self) => self.items[--self.len];
fn Type first_of(Stack* s) => s.items[0];

module app;
import std::io, stack;

// A method added to ONE instance only (Type is not in scope here).
fn int Stack{int}.total(&self)
{
	int t;
	for (int i = 0; i < self.len; i++) t += self.items[i];
	return t;
}

fn void main()
{
	Stack{int} s;
	s.push(1);
	s.push(2);
	s.push(3);
	io::printn(s.total());
	io::printn(stack::first_of{int}(&s));   // module prefix + {args}
	io::printn(s.pop());
}
