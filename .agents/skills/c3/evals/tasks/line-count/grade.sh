source "$(dirname "$0")/../../lib.sh"
build_single
printf 'a\nb\nc\n' > "$work/three.txt"
printf 'a\nb' > "$work/two.txt"
expect_output "$("$work/prog" "$work/three.txt")" "3"
expect_output "$("$work/prog" "$work/two.txt")" "2"
out=$("$work/prog" "$work/missing.txt"); code=$?
expect_output "$out" "error"; [ $code -eq 1 ] || { echo "exit code $code, want 1"; exit 1; }
