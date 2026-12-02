source "$(dirname "$0")/../../lib.sh"
build_single
grep -q '\$foreach' "$sol/main.c3" || { echo "no \$foreach"; exit 1; }
grep -q '::members' "$sol/main.c3" || { echo "no ::members"; exit 1; }
expect_output "$("$work/prog")" $'port = 8080\nverbose = true\nname = csq\nx = 1\ny = 2'
