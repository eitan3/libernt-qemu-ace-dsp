#!/bin/bash
# WIFI-3 0-warning gate for iwlbe.sys: force a recompile of the driver's units (mtime only)
# with the named target and count every compiler warning and error in the output.
set -u
R=/home/megan/Projects/LiberNT
O=$R/output-Clang-amd64-debug
LOG=/tmp/wifi3/build-gate.log
cd "$O" || exit 2
for f in "$R"/drivers/network/dd/iwlbe/*.c; do
    touch "$f"
done
CCACHE_DISABLE=1 ninja -C "$O" iwlbe.sys iwlbe_inf_files > "$LOG" 2>&1
rc=$?
echo "ninja rc=$rc; compile steps: $(grep -c 'Building C object' "$LOG"); link steps: $(grep -c 'Linking' "$LOG")"
echo "warnings: $(grep -c 'warning:' "$LOG")  errors: $(grep -c 'error:' "$LOG")"
grep 'warning:\|error:' "$LOG" | sed "s#$R/##" | head -20
p="$O/drivers/network/dd/iwlbe/iwlbe.sys"
[ -f "$p" ] && printf '%-10s %s  %s bytes\n' "iwlbe.sys" "$(sha256sum "$p" | cut -c1-16)" "$(stat -c %s "$p")"
exit $rc
