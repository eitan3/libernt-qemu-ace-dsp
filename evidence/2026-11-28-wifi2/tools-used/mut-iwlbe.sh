#!/bin/bash
# mut-iwlbe.sh -- mutation check of an iwlbe host test. Each row mutates a COPY of the driver's
# headers (never the tree), compiles the test against the copy and expects the test to fail.
# A mutant that leaves the test green is a survivor and is reported as such.
# usage: bash mut-iwlbe.sh <test-source> <out-dir>   (rows on stdin; env EXTRA: more compiler flags)
#   rows (stdin): name@file@sed-expression@what it breaks   ("@" nowhere else in a row)
set -u
ulimit -c 0
TEST="${1:?test source}"
OUT="${2:?out dir}"
DRV=<home>/Projects/LiberNT/drivers/network/dd/iwlbe
FILES="iwlhw.h iwlboot.h iwlfw.h fwparse.c"
mkdir -p "$OUT"
for f in $FILES; do cp "$DRV/$f" "$OUT/"; done
CC="cc -Wall -Wextra -Werror -I$OUT -I$(dirname "$TEST") ${EXTRA:-}"
$CC -o "$OUT/test" "$TEST" || { echo "baseline compile failed"; exit 2; }
"$OUT/test" > "$OUT/baseline.txt" 2>&1; base=$?
echo "baseline rc=$base: $(tail -1 "$OUT/baseline.txt")"
[ $base -eq 0 ] || exit 2
survivors=0; killed=0
while IFS='@' read -r name file expr what; do
    [ -z "${name:-}" ] && continue
    case "$name" in \#*) continue;; esac
    cp "$DRV/$file" "$OUT/$file"
    sed -i -e "$expr" "$OUT/$file"
    if cmp -s "$DRV/$file" "$OUT/$file"; then echo "!! $name: the sed changed nothing: $expr"; survivors=$((survivors+1)); continue; fi
    $CC -o "$OUT/test" "$TEST" 2> "$OUT/$name.compile.txt"; rc=$?
    if [ $rc -ne 0 ]; then verdict="KILLED (compile)"; killed=$((killed+1));
    else "$OUT/test" > "$OUT/$name.run.txt" 2>&1; rc=$?
        if [ $rc -eq 0 ]; then verdict="SURVIVED"; survivors=$((survivors+1)); else verdict="KILLED (rc $rc: $(grep -m1 -o 'Assertion .*failed' "$OUT/$name.run.txt" | cut -c1-100))"; killed=$((killed+1)); fi
    fi
    printf '%-6s %-30s %s\n' "$name" "$verdict" "$what"
    cp "$DRV/$file" "$OUT/$file"
done
echo "mutation check: $killed killed, $survivors survivors"
[ $survivors -eq 0 ]
