source "$(dirname "$0")/../../lib.sh"
build_single
grep -q 'bitstruct' "$sol/main.c3" || { echo "no bitstruct"; exit 1; }
grep -Eq '@require' "$sol/main.c3" || { echo "no @require contract"; exit 1; }
expect_output "$("$work/prog" 4)" "r-- 4"
expect_output "$("$work/prog" 6)" "rw- 6"
expect_output "$("$work/prog" 1)" "--x 1"
"$work/prog" 9 >/dev/null 2>&1 && { echo "mode 9 exited 0, want contract failure"; exit 1; }
exit 0
