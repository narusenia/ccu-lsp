# Helpers for task graders. Source from tasks/<name>/grade.sh.
set -u
sol="$(cd "$1" && pwd)"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT

# build_single: compile $sol/main.c3 to $work/prog
build_single() {
  [ -f "$sol/main.c3" ] || { echo "missing main.c3"; exit 1; }
  (cd "$work" && c3c compile -o prog "$sol/main.c3") >"$work/build.log" 2>&1 || { tail -20 "$work/build.log"; exit 1; }
}

# expect_output <actual> <expected>
expect_output() {
  if [ "$1" != "$2" ]; then
    echo "--- expected"; printf '%s\n' "$2"; echo "--- actual"; printf '%s\n' "$1"; exit 1
  fi
}
