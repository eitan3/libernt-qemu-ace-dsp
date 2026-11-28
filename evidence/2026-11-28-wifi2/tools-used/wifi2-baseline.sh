#!/bin/bash
# wifi2-baseline.sh -- the attribution of the two failing apitests: the same two tests on the
# master-family image (test-audio-p5final, none of this branch's drivers in it), a fresh overlay,
# a fresh data disk, no test device nodes. Under ICOUNT=1, one VM.
set -u
export IMG=<home>/libernt-build-logs/test-audio-p5final-486b024c9b1
export OVERLAY=wifi2-baseline
export POUCH=/tmp/wifi2/pouch/baseline.img
RUN=baseline
. /tmp/wifi2/tools/vmcommon.sh
start_vm

sleep 100
g shot 00-boot
g key esc; sleep 5
g key ret; sleep 5
g shot 01-after-wizard
console 6 15
pouchfind || { log "!! no data disk drive"; s5; exit 2; }
D=$PDRV
log "the rows type $D:"

for t in WlanAutoSwitch WlanReconnectAfterLostRoam; do
    g type "$D:\\wlanapi_apitest.exe $t > $D:\\bl-$t.txt 2>&1"; g key ret
    for i in $(seq 1 150); do
        if pouch_text "bl-$t.txt" 2>/dev/null | grep -aq "tests executed"; then break; fi
        sleep 2
    done
    log "$t after about $((i * 2)) s: $(pouch_text "bl-$t.txt" 2>/dev/null | tr '\n' ' ' | grep -ao '[a-zA-Z]*: [0-9]* tests executed.*' | cut -c1-120)"
    log "$t failing lines: $(pouch_text "bl-$t.txt" 2>/dev/null | grep -a 'Test failed' | tr '\n' ' ' | cut -c1-400)"
done
sleep 5
g shot 02-after
s5
