#!/bin/bash
# WIFI-4 0-warning gate: force a recompile of a target's units (mtime only) and count every
# compiler warning and error in the output.
# Usage: TOUCHES="dir1 dir2" build-gate.sh TAG TARGET [TARGET...]
# (TOUCHES: directories whose *.c files are touched; the targets are named ninja targets)
set -u
TAG=$1; shift
R=<home>/Projects/LiberNT
O=$R/output-Clang-amd64-debug
mkdir -p /tmp/wifi4
LOG=/tmp/wifi4/build-$TAG.log
cd "$O" || exit 2
for d in $TOUCHES; do
    for f in "$R"/$d/*.c; do touch "$f"; done
done
BEFORE=$(date +%s)
CCACHE_DISABLE=1 ninja -C "$O" "$@" > "$LOG" 2>&1
rc=$?
echo "targets: $*  (touched: $TOUCHES)"
echo "ninja rc=$rc; compile steps: $(grep -c 'Building C object' "$LOG"); link steps: $(grep -c 'Linking' "$LOG"); seconds: $(( $(date +%s) - BEFORE ))"
echo "warnings: $(grep -c 'warning:' "$LOG")  errors: $(grep -c 'error:' "$LOG")"
grep 'warning:\|error:' "$LOG" | sed "s#$R/##" | head -20
for t in "$@"; do
    case "$t" in
        iwlbe.sys) p="$O/drivers/network/dd/iwlbe/iwlbe.sys" ;;
        hal.dll) p="$O/hal/halx86/hal.dll" ;;
        ndis.sys) p="$O/drivers/network/ndis/ndis.sys" ;;
        *) p="" ;;
    esac
    [ -n "$p" ] && [ -f "$p" ] && printf '%-12s %s  %s bytes\n' "$t" "$(sha256sum "$p" | cut -c1-16)" "$(stat -c %s "$p")"
done
exit $rc
