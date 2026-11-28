#!/bin/bash
# wifi2-apitests.sh -- the WIFI-2 vwifi regression: one boot of the network image under ICOUNT=1 with
# the new drivers on the data disk, then the wlanapi apitests (Wine harness: one test per run, by name),
# each run's output on the data disk. The data disk is D: (pouchfind checks it).
set -u
RUN=apitests
. /tmp/wifi2/tools/vmcommon.sh
start_vm

sleep 100
g shot 00-boot
g key esc; sleep 5
g key ret; sleep 5
g shot 01-after-wizard
console 6 15
pouchfind || { log "!! no data disk drive"; s5; exit 2; }
D=$PDRV   # the letter the guest gave the pouch (D: on the first boots, E: on the next)
log "the rows type $D:"

for t in wlanapi WlanAdapterIdentity WlanAutoSwitch WlanConnectionRecovery WlanIfTableChurn \
         WlanIhvControl WlanProfileKeyMaterial WlanReconnectAfterLostRoam WlanScanDetachRace WlanStalledHandshake; do
    g type "$D:\\wlanapi_apitest.exe $t > $D:\\wl-$t.txt 2>&1"; g key ret
    for i in $(seq 1 150); do   # a hard cap of 300 s per test; the Wine harness ends with "N tests executed"
        if pouch_text "wl-$t.txt" 2>/dev/null | grep -aq "tests executed"; then break; fi
        sleep 2
    done
    log "$t after about $((i * 2)) s: $(pouch_text "wl-$t.txt" 2>/dev/null | tr '\n' ' ' | grep -ao '[a-z]*: [0-9]* tests executed.*' | cut -c1-120)"
    g type "echo done-$t > $D:\\done-$t.txt"; g key ret
done
sleep 5
g shot 02-after-apitests
s5
