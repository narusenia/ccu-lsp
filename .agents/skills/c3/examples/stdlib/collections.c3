// expect: 2=4
// expect: len=5 first=3 [2]=4 [3, 1, 4, 1, 5]
// expect: bob=42 zed=0 miss=builtin::NOT_FOUND
// expect: amy:30
// expect: temp=[x]
import std::io, std::collections::list, std::collections::map;

fn void main()
{
	List{int} nums;                 // zero value works but allocates from tmem; init(mem) for long-lived
	defer nums.free();
	nums.push(3);
	nums.push(1);
	nums.push_all({ 4, 1, 5 });
	foreach (i, n : nums)
	{
		if (i < 3) io::printfn("%d=%d", i, n);
	}
	io::printfn("len=%d first=%d [2]=%d %s", nums.len(), nums.first()!!, nums[2], nums);

	HashMap{String, int} ages;
	ages.init(mem);                 // required for long-lived maps: a zero value uses tmem
	defer ages.free();
	ages["bob"] = 42;               // same as ages.set("bob", 42)
	ages.set("amy", 30);
	int bob = ages["bob"]!!;        // get / [] return Value? (optional)
	int zed = ages.get("zed") ?? 0;
	if (catch err = ages.get("zed")) io::printfn("bob=%d zed=%d miss=%s", bob, zed, err);
	foreach (e : ages.iter())
	{
		if (e.key == "amy") io::printfn("%s:%d", e.key, e.value);
	}

	@pool()                         // temp allocations freed at end of scope
	{
		List{String} tl;
		tl.tinit();
		tl.push("x");
		io::printfn("temp=%s", tl);
	};
}
