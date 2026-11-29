#!/bin/bash
# WIFI-4 mutation rows for the TLV-68 program-counter table parser: each mutant is a copy of the
# driver directory with one change, the host test built against the copy and run (it must fail).
set -u
R=<home>/Projects/LiberNT
T=$R/submodules/host-tests/iwlbe
D=$R/drivers/network/dd/iwlbe
IMG=$D/fw/iwlwifi-gl-c0-fm-c0-c109.ucode
M=/tmp/wifi4/mut; mkdir -p "$M"
run() { # name file sedexpr
    local n=$1 f=$2 e=$3 dir=$M/$1
    rm -rf "$dir"; mkdir -p "$dir"; cp "$D"/*.h "$D"/fwparse.c "$dir"/
    sed -i "$e" "$dir/$f" || exit 2
    if cmp -s "$dir/$f" "$D/$f"; then echo "mutant $n: sed changed nothing in $f"; return; fi
    cc -std=gnu11 -Wall -Wextra -I "$T" -I "$dir" -I "$R/sdk/include/xdk" -DIWL_UCODE_IMAGE="\"$IMG\"" \
        "$T/t_fwparse.c" -o "$M/bin-$n" 2> "$M/$n.build" || { echo "mutant $n: BUILD FAILED"; head -5 "$M/$n.build"; return; }
    "$M/bin-$n" > "$M/$n.out" 2>&1; rc=$?
    printf '%-4s %-28s rc=%s  %s\n' "$n" "$(echo "$e" | cut -c1-28)" "$rc" "$(grep -m1 'Assertion\|assert' "$M/$n.out" | cut -c1-90)"
}
run m1 iwlhw.h   's/#define IWL_PC_ENTRY_SIZE               (IWL_PC_NAME_LENGTH + 4)/#define IWL_PC_ENTRY_SIZE               (IWL_PC_NAME_LENGTH + 2)/'
run m2 fwparse.c 's/Index + IWL_PC_NAME_LENGTH)/Index + IWL_PC_NAME_LENGTH - 4)/'
run m3 fwparse.c 's/Index + IWL_PC_ENTRY_SIZE <= Length/Index < Length/'
run m4 fwparse.c 's/case IWL_TLV_CURRENT_PC:/case 67:/'
run m5 fwparse.c 's/Fw->PcCount < IWL_PC_MAX;/Fw->PcCount < IWL_PC_MAX + 1;/'
