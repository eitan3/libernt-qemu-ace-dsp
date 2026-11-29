#!/bin/bash
# match-mutations.sh -- the mutation rows of WIFI-6c for the service's BSS-to-profile rule
# (base/services/wlansvc/match.h): each mutant is a sed edit of a copy of the header; the host test
# t_match.c is compiled against the copy and must FAIL (the row is killed) for every mutant.
set -u
R=<home>/Projects/LiberNT
T=$R/submodules/host-tests/wlansvc/t_match.c
W=/tmp/wifi6c/mut; mkdir -p "$W"
[ "${1:-}" = "--baseline" ] || : > /tmp/wifi6c/match-mutations.txt
run() {   # run <name> <sed-script>
    local name=$1 script=$2
    mkdir -p "$W/$name"; sed "$script" "$R/base/services/wlansvc/match.h" > "$W/$name/match.h"
    if cmp -s "$W/$name/match.h" "$R/base/services/wlansvc/match.h"; then echo "| $name | (the edit did not apply) | NOT APPLIED |" | tee -a /tmp/wifi6c/match-mutations.txt; return; fi
    cc -Wall -Wextra -I"$W/$name" "$T" -o "$W/$name/t_match" 2>&1 | grep -v '^$' | head -3
    "$W/$name/t_match" > "$W/$name.out" 2>&1; rc=$?
    printf '| %s | rc=%d %s | %s |\n' "$name" "$rc" "$(grep -o 't_match.c: [^:]*: got' "$W/$name.out" | head -1 | sed 's/t_match.c: //; s/: got//')" "$([ $rc -ne 0 ] && echo killed || echo SURVIVED)" | tee -a /tmp/wifi6c/match-mutations.txt
}
echo "| mutant | change | verdict |" | tee /tmp/wifi6c/match-mutations.txt
echo "|---|---|---|" | tee -a /tmp/wifi6c/match-mutations.txt
echo "| m1 | a hidden BSS matches without nonBroadcast |" >> /tmp/wifi6c/match-mutations.txt
run m1 's/return NonBroadcast \&\& ScanLen/return ScanLen/'
echo "| m2 | a hidden BSS matches whatever the scan probed for |" >> /tmp/wifi6c/match-mutations.txt
run m2 's/return NonBroadcast \&\& ScanLen == ProfileLen \&\&/return NonBroadcast \&\& (1) \&\&/'
echo "| m3 | the scan name is compared by length only |" >> /tmp/wifi6c/match-mutations.txt
run m3 's/memcmp(Scan, Profile, ProfileLen) == 0/1/'
echo "| m4 | a visible BSS is compared by length only |" >> /tmp/wifi6c/match-mutations.txt
run m4 's/return BssLen == ProfileLen \&\& memcmp(Bss, Profile, ProfileLen) == 0;/return BssLen == ProfileLen;/'
echo "| m5 | the scan name may be longer (the length check dropped) |" >> /tmp/wifi6c/match-mutations.txt
run m5 's/ScanLen == ProfileLen \&\&$/ScanLen >= ProfileLen \&\&/'
echo "--- the unmutated header:" | tee -a /tmp/wifi6c/match-mutations.txt
mkdir -p "$W/base"; cp "$R/base/services/wlansvc/match.h" "$W/base/"; cc -Wall -Wextra -I"$W/base" "$T" -o "$W/base/t_match" && "$W/base/t_match" | tee -a /tmp/wifi6c/match-mutations.txt
