#!/bin/bash
# 0-warning gate: force a full recompile of the three drivers (mtime only; no content change)
# with the named targets and count every compiler warning and error in the output.
set -u
R=<home>/Projects/LiberNT
O=$R/output-Clang-amd64-debug
LOG=/tmp/wifi2/build-gate.log
cd "$O" || exit 2
for f in "$R"/drivers/network/dd/iwlbe/*.c "$R"/drivers/network/dd/rtl8125/*.c "$R"/drivers/usb/usbasix/usbasix.c; do
    touch "$f"
done
ninja -C "$O" iwlbe.sys rtl8125.sys usbasix.sys iwlbe_inf_files rtl8125_inf_files > "$LOG" 2>&1
rc=$?
echo "ninja rc=$rc; compile steps: $(grep -c 'Building C object' "$LOG"); link steps: $(grep -c 'Linking' "$LOG")"
echo "warnings: $(grep -c 'warning:' "$LOG")  errors: $(grep -c 'error:' "$LOG")"
grep 'warning:\|error:' "$LOG" | sed "s#$R/##" | head -20
for m in iwlbe rtl8125 usbasix; do
    p="$O/drivers/network/dd/$m/$m.sys"; [ "$m" = usbasix ] && p="$O/drivers/usb/usbasix/usbasix.sys"
    [ -f "$p" ] && printf '%-10s %s  %s bytes\n' "$m.sys" "$(sha256sum "$p" | cut -c1-16)" "$(stat -c %s "$p")"
done
exit $rc
