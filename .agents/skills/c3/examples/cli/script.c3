#!/usr/bin/env -S c3c -q compile-run --run-once
// Run as ./script.c3 (chmod +x). Pass program args after `--`: ./script.c3 -- a b
// expect: script ok
import std::io;

fn void main(String[] args)
{
	io::printfn("script ok, %d arg(s)", args.len); // args[0] is the binary path
}
