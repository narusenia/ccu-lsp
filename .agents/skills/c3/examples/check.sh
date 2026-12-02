#!/usr/bin/env bash
# Verify every example against the installed c3c.
#   examples/<topic>/*.c3   must compile; files with `fn ... main(` must also run and exit 0.
#                           An optional `// expect: <text>` line must appear in stdout.
#   examples/errors/*.c3    must FAIL to compile; each `// error: <text>` line must appear in the output.
set -u
cd "$(dirname "$0")"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
pass=0; fail=0
report() { if [ "$1" = ok ]; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL $2: $3"; fi; }

while IFS= read -r f; do
  abs="$PWD/$f"
  if [[ $f == errors/* ]]; then
    out=$( (cd "$tmp" && c3c compile -C "$abs") 2>&1 ) && { report bad "$f" "compiled but should fail"; continue; }
    ok=ok
    while IFS= read -r want; do
      grep -qF -- "$want" <<<"$out" || { ok=bad; report bad "$f" "missing error: $want"; }
    done < <(sed -n 's|^// error: ||p' "$f")
    [ $ok = ok ] && report ok "$f"
  elif grep -qE '^fn (void|int) main\(' "$f"; then
    out=$( (cd "$tmp" && c3c compile-run -o ex "$abs") 2>&1 ) || { report bad "$f" "$(tail -5 <<<"$out")"; continue; }
    ok=ok
    while IFS= read -r want; do
      grep -qF -- "$want" <<<"$out" || { ok=bad; report bad "$f" "missing output: $want"; }
    done < <(sed -n 's|^// expect: ||p' "$f")
    [ $ok = ok ] && report ok "$f"
  else
    out=$( (cd "$tmp" && c3c compile -C "$abs") 2>&1 ) && report ok "$f" || report bad "$f" "$(tail -5 <<<"$out")"
  fi
done < <(find . -name '*.c3' | sed 's|^\./||' | sort)

echo "passed: $pass, failed: $fail"
[ $fail -eq 0 ]
