source "$(dirname "$0")/../../lib.sh"
build_single
grep -q 'interface' "$sol/main.c3" || { echo "no interface used"; exit 1; }
expect_output "$("$work/prog")" "24.00"
