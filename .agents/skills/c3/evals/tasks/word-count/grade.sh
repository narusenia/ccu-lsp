source "$(dirname "$0")/../../lib.sh"
build_single
grep -q 'HashMap' "$sol/main.c3" || { echo "no HashMap used"; exit 1; }
expect_output "$("$work/prog")" $'and 2\nbird 1\ncat 1\ndog 1\nthe 3'
