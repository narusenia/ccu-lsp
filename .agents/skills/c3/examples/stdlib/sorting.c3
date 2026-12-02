// expect: 1 2 3
// expect: cat dog
import std::io, std::sort;

fn void main()
{
	int[] nums = { 3, 1, 2 };
	quicksort(nums);                          // @builtin macro: no module prefix needed
	io::printfn("%d %d %d", nums[0], nums[1], nums[2]);
	String[] words = { "dog", "cat" };
	quicksort(words, fn int(String a, String b) => a.compare_to(b));
	io::printfn("%s %s", words[0], words[1]);
}
