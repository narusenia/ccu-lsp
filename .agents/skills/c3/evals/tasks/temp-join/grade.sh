source "$(dirname "$0")/../../lib.sh"
build_single
grep -q '@pool' "$sol/main.c3" || { echo "no @pool scope"; exit 1; }
expect_output "$("$work/prog")" "alpha-beta-gamma"
