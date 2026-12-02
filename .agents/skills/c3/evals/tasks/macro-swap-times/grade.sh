source "$(dirname "$0")/../../lib.sh"
build_single
grep -Eq 'macro[^(]*@swap\(#' "$sol/main.c3" || { echo "@swap does not take #expr parameters"; exit 1; }
grep -Eq 'macro[^(]*@times\([^)]*;[[:space:]]*@body' "$sol/main.c3" || { echo "@times has no trailing @body"; exit 1; }
expect_output "$("$work/prog")" $'3 2 1\ntick 0\ntick 1\ntick 2'
