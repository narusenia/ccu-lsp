module greeter::text;

fn String greeting(Allocator alloc, String name) => string::format(alloc, "Hello, %s!", name);
