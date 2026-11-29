#!/bin/bash
# wifi6c-hidden2.sh -- the second WIFI-6c boot: the corrected WlanHiddenNetwork (and WlanIhvControl,
# whose byte-reversal echo shares OID_DOT11_NIC_SPECIFIC_EXTENSION with the vendor command) on a
# fresh overlay with the same binaries.
set -u
RUN=${RUN:-hidden2}
OVERLAY=${OVERLAY:-wifi6c-hidden2}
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
cmd net-stop.txt "net stop wlansvc"
cmd copy-svc.txt "copy /y $D:\\wlansvc.exe %SystemRoot%\\system32\\wlansvc.exe"
cmd copy-drv.txt "copy /y $D:\\vwifi.sys %SystemRoot%\\system32\\drivers\\vwifi.sys && copy /y $D:\\nwifi.sys %SystemRoot%\\system32\\drivers\\nwifi.sys"
cmd net-start.txt "net start wlansvc"
cmd dir-new.txt "dir %SystemRoot%\\system32\\wlansvc.exe %SystemRoot%\\system32\\drivers\\vwifi.sys"
for t in WlanHiddenNetwork WlanIhvControl; do
    g type "$D:\\wlanapi_apitest.exe $t > $D:\\wl-$t.txt 2>&1"; g key ret
    for i in $(seq 1 150); do   # a hard cap of 300 s per test; the Wine harness ends with "N tests executed"
        if pouch_text "wl-$t.txt" 2>/dev/null | grep -aq "tests executed"; then break; fi
        sleep 2
    done
    log "$t after about $((i * 2)) s: $(pouch_text "wl-$t.txt" 2>/dev/null | tr '\n' ' ' | grep -ao '[a-zA-Z]*: [0-9]* tests executed.*' | cut -c1-120)"
done
sleep 3
g shot 02-after-apitests
s5
