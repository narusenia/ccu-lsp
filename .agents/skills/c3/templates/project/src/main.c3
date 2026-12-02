module greeter;
import std::io, greeter::text;

extern fn CInt c_add(CInt a, CInt b);     // defined in csrc/cadd.c

fn int main(String[] args)
{
	String name = args.len > 1 ? args[1] : "world";
	io::printfn("%s (c_add=%d)", text::greeting(tmem, name), c_add(2, 3));
	return 0;
}
