#!/usr/bin/env bash
# Usage: grade.sh <results-dir>   (each task's solution in <results-dir>/<task>/)
# Grades the final solution and the first draft (main.first.c3, or first/ for project tasks).
set -u
here="$(cd "$(dirname "$0")" && pwd)"
results="$(cd "$1" && pwd)"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
final=0; first=0; total=0

# run_grader <task-dir> <solution-dir>: prints PASS/FAIL, details on failure
run_grader() {
  local out
  [ -d "$2" ] || { echo "FAIL (missing)"; return 1; }
  if out=$(bash "$1/grade.sh" "$2" 2>&1); then echo PASS; return 0; fi
  echo FAIL; [ -n "${out:-}" ] && sed 's/^/      /' <<<"$out" | tail -8; return 1
}

for t in "$here"/tasks/*/; do
  name=$(basename "$t"); total=$((total+1)); sol="$results/$name"
  draft="$tmp/$name"; mkdir -p "$draft"
  if [ -f "$sol/main.first.c3" ]; then cp "$sol/main.first.c3" "$draft/main.c3"
  elif [ -d "$sol/first" ]; then cp -R "$sol/first/." "$draft"
  else rmdir "$draft"; fi
  echo "$name"
  r=$(run_grader "$t" "$sol") && final=$((final+1)); echo "  final $r"
  r=$(run_grader "$t" "$draft") && first=$((first+1)); echo "  first $r"
done
echo "first-try: $first/$total"
echo "final:     $final/$total"
