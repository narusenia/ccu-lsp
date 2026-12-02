source "$(dirname "$0")/../../lib.sh"
build_single
expect_output "$("$work/prog")" $'ok 8080\nerror NOT_A_NUMBER\nerror OUT_OF_RANGE'
