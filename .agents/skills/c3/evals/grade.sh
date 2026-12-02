#!/usr/bin/env bash
# Usage: grade.sh <results-dir>   (each task's solution in <results-dir>/<task>/)
set -u
here="$(cd "$(dirname "$0")" && pwd)"
results="$(cd "$1" && pwd)"
pass=0; total=0
for t in "$here"/tasks/*/; do
  name=$(basename "$t"); total=$((total+1))
  if [ -d "$results/$name" ] && out=$(bash "$t/grade.sh" "$results/$name" 2>&1); then
    pass=$((pass+1)); echo "PASS $name"
  else
    echo "FAIL $name"; [ -n "${out:-}" ] && sed 's/^/    /' <<<"$out" | tail -8
  fi
  out=
done
echo "score: $pass/$total"
