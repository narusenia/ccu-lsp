// expect: total 6
// expect: error PARSE_FAILED
// expect: a-b
module idioms;
import std::io, std::collections::list;

excuse PARSE_FAILED;

struct Counter
{
	int total;
}

fn void Counter.add(&self, int n) => self.total += n;

<*
 @param [in] s : "decimal text"
 @return "the parsed value"
*>
fn int? parse(String s)
{
	int? n = s.to_int();
	if (catch n) return PARSE_FAILED~;
	return n;
}

fn void main()
{
	List{int} values;
	defer values.free();
	foreach (s : (String[]){ "1", "2", "3" }) values.push(parse(s)!!);

	Counter c;
	foreach (v : values) c.add(v);
	io::printfn("total %d", c.total);

	if (catch err = parse("x"))
	{
		io::printfn("error %s", err == PARSE_FAILED ? "PARSE_FAILED" : "other");
	}

	@pool()
	{
		String joined = "a".tconcat("-").tconcat("b");
		io::printn(joined);
	};
}
