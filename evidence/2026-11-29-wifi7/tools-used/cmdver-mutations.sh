#!/bin/bash
# WIFI-7 mutation rows for the TLV-48 command-version parser and its lookups: each mutant is a copy
# of the driver directory with one change, the host test built against the copy and run (it must fail).
set -u
R=<home>/Projects/LiberNT
T=$R/submodules/host-tests/iwlbe
D=$R/drivers/network/dd/iwlbe
IMG=$D/fw/iwlwifi-gl-c0-fm-c0-c109.ucode
M=/tmp/wifi7/mut; rm -rf "$M"; mkdir -p "$M"
pass=0; fail=0
run() { # name file sedexpr
    local n=$1 f=$2 e=$3 dir=$M/$1
    rm -rf "$dir"; mkdir -p "$dir"; cp "$D"/*.h "$D"/fwparse.c "$dir"/
    sed -i "$e" "$dir/$f" || exit 2
    if cmp -s "$dir/$f" "$D/$f"; then echo "mutant $n: sed changed nothing in $f"; fail=$((fail+1)); return; fi
    if cc -std=gnu11 -Wall -Wextra -I "$T" -I "$dir" -I "$R/sdk/include/xdk" -DIWL_UCODE_IMAGE="\"$IMG\"" \
        "$T/t_fwparse.c" -o "$M/bin-$n" 2> "$M/$n.build"; then
        "$M/bin-$n" > "$M/$n.out" 2>&1; rc=$?
        if [ $rc -eq 0 ]; then printf '%-4s %-52s rc=0  SURVIVED\n' "$n" "$(echo "$e" | cut -c1-52)"; fail=$((fail+1)); return; fi
        printf '%-4s %-52s rc=%s  %s\n' "$n" "$(echo "$e" | cut -c1-52)" "$rc" "$(grep -m1 'Assertion' "$M/$n.out" | sed 's/.*t_fwparse.c:\([0-9]*\): \([A-Za-z]*\): /\1 \2 /' | cut -c1-70)"
    else
        printf '%-4s %-52s BUILD FAILED (a pinned constant changed): %s\n' "$n" "$(echo "$e" | cut -c1-52)" "$(grep -m1 -o 'static assertion failed: "[^"]*"' "$M/$n.build" | cut -c1-70)"
    fi
    pass=$((pass+1))
}
run m1 iwlhw.h   's/#define IWL_FW_CMD_VERSION_ENTRY_SIZE    4/#define IWL_FW_CMD_VERSION_ENTRY_SIZE    3/'
run m2 fwparse.c 's/Entry = IwlFindCmdVersion(Fw, Group ? Group : IWL_GRP_LONG, Command);/Entry = IwlFindCmdVersion(Fw, Group, Command);/'
run m3 fwparse.c 's/Index + IWL_FW_CMD_VERSION_ENTRY_SIZE <= Length \&\& Fw->CmdVersionCount/Index < Length \&\& Fw->CmdVersionCount/'
run m4 fwparse.c 's/Entry->NotificationVersion = Data\[Offset + Index + 3\];/Entry->NotificationVersion = Data[Offset + Index + 2];/'
run m5 fwparse.c 's/if (Version != IWL_FW_CMD_VER_UNKNOWN \&\& Version >= 8)/if (Version >= 8)/'
run m6 fwparse.c 's/Fw->CmdVersionCount < IWL_FW_CMD_VERSION_MAX;/Fw->CmdVersionCount <= IWL_FW_CMD_VERSION_MAX;/'
run m7 fwparse.c 's/Entry->Group = Data\[Offset + Index + 1\];/Entry->Group = Data[Offset + Index];/'
echo "mutants killed: $pass, survived or unchanged: $fail"
