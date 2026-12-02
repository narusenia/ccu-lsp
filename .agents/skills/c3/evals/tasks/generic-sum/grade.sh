source "$(dirname "$0")/../../lib.sh"
build_single
expect_output "$("$work/prog")" $'15\n3.75'
