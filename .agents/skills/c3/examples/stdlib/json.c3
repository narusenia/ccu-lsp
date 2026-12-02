// expect: name=c3 n=3 ok=true
// expect: tag a
// expect: missing=builtin::NOT_FOUND
// expect: {"k":1,"s":"v"}
// expect: parse error=json::UNEXPECTED_CHARACTER
import std::io, std::encoding::json, std::collections::object;

fn void main()
{
	Object* root = json::tparse(`{"name":"c3","tags":["a","b"],"n":3,"ok":true}`)!!;
	io::printfn("name=%s n=%d ok=%s", root.get_string("name")!!, root.get_int("n")!!, root.get_bool("ok")!!);
	Object* tags = root.get("tags")!!;
	for (sz i = 0; i < tags.get_len(); i++) io::printfn("tag %s", tags.get_string_at(i)!!);
	if (catch e = root.get("missing")) io::printfn("missing=%s", e);

	Object* o = object::new_obj(mem);     // heap object tree: free the root
	defer o.free();
	o.set("k", 1);
	o.set("s", "v");
	io::printfn("%s", o);                 // %s serializes to JSON

	if (catch e = json::tparse(`{bad`)) io::printfn("parse error=%s", e);
}
