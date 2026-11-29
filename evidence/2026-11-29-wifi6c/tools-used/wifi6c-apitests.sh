#!/bin/bash
# wifi6c-apitests.sh -- the WIFI-6c vwifi proof: one boot of image #6 under ICOUNT=1 with a fresh
# overlay (disk/wifi6c-apitests.qcow2), the rebuilt wlansvc.exe, vwifi.sys and the wlanapi apitest
# (with WlanHiddenNetwork and WlanNoReconnectAfterManualDisconnect) copied over the installed ones
# (the service stopped for the copy and started again), then the wlanapi apitests by name (Wine
# harness: one test per run), the new ones first, each run's output on the data disk.
set -u
RUN=${RUN:-apitests}
OVERLAY=${OVERLAY:-wifi6c-apitests}
. /tmp/wifi6c/tools/vmcommon.sh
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
cmd sysroot.txt "echo %SystemRoot%"
cmd dir-sys.txt "dir %SystemRoot%\\system32\\wlansvc.exe %SystemRoot%\\system32\\drivers\\vwifi.sys %SystemRoot%\\system32\\drivers\\nwifi.sys"

# the rebuilt service and drivers over the installed ones: the service is stopped for the copy
cmd net-stop.txt "net stop wlansvc"
cmd copy-svc.txt "copy /y $D:\\wlansvc.exe %SystemRoot%\\system32\\wlansvc.exe"
cmd copy-drv.txt "copy /y $D:\\vwifi.sys %SystemRoot%\\system32\\drivers\\vwifi.sys && copy /y $D:\\nwifi.sys %SystemRoot%\\system32\\drivers\\nwifi.sys && copy /y $D:\\iwlbe.sys %SystemRoot%\\system32\\drivers\\iwlbe.sys"
cmd net-start.txt "net start wlansvc"
cmd dir-new.txt "dir %SystemRoot%\\system32\\wlansvc.exe %SystemRoot%\\system32\\drivers\\vwifi.sys"
cmd ver.txt "ver"

for t in WlanHiddenNetwork WlanNoReconnectAfterManualDisconnect WlanIhvControl WlanAutoSwitch WlanProfileKeyMaterial \
         wlanapi WlanLinkQuality WlanReconnectAfterLostRoam WlanConnectionRecovery WlanAdapterIdentity WlanIfTableChurn WlanScanDetachRace; do
    g type "$D:\\wlanapi_apitest.exe $t > $D:\\wl-$t.txt 2>&1"; g key ret
    for i in $(seq 1 150); do   # a hard cap of 300 s per test; the Wine harness ends with "N tests executed"
        if pouch_text "wl-$t.txt" 2>/dev/null | grep -aq "tests executed"; then break; fi
        sleep 2
    done
    log "$t after about $((i * 2)) s: $(pouch_text "wl-$t.txt" 2>/dev/null | tr '\n' ' ' | grep -ao '[a-zA-Z]*: [0-9]* tests executed.*' | cut -c1-120)"
    g type "echo done-$t > $D:\\done-$t.txt"; g key ret
done
sleep 5
g shot 02-after-apitests
s5
