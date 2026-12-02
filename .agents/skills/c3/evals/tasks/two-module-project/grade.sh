source "$(dirname "$0")/../../lib.sh"
[ -f "$sol/project.json" ] || { echo "missing project.json"; exit 1; }
cp -R "$sol/." "$work/p" 2>/dev/null || { mkdir -p "$work/p"; cp -R "$sol/." "$work/p"; }
rm -rf "$work/p/build" "$work/p/out"
(cd "$work/p" && c3c build) >"$work/build.log" 2>&1 || { tail -20 "$work/build.log"; exit 1; }
bin=$(find "$work/p" -type f -name greeter -perm -u+x | head -1)
[ -n "$bin" ] || { echo "no greeter executable"; exit 1; }
grep -rq 'module greeter::util' "$work/p/src" || { echo "no greeter::util module"; exit 1; }
expect_output "$("$bin")" "hello, c3"
