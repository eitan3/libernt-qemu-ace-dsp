#!/bin/bash
# wifi2-rows.sh -- the WIFI-2 VM round: one boot of the network image under ICOUNT=1 (vmcommon.sh:
# q35, TCG, -smp 1) with the new drivers on the data disk. The data disk is D: (pouchfind checks it).
#   D0  dir D:\ : the console sees the pouch's files
#   R1  rtl8125: a root-enumerated pseudo device with the test INF -> DriverEntry registers (the
#       "registered with NDIS" line), then Initialize must fail at the hardware access;
#   R2  iwlbe: the same for the new iwlbe.sys -> Initialize must stop at the register window;
#   R3  vwifi: the wlanapi apitests (the classic-model stack above the miniports) must still pass.
# The monitor serves one client at a time; the guest is driven only through tools/guest.sh and the serial log.
set -u
RUN=rows
. /tmp/wifi2/tools/vmcommon.sh
start_vm

# the desktop of the installed image: the first boot opens "LiberNT Setup" on its language page
# (02-console.png of the first attempt); the installer is cancelled, not stepped through
sleep 100
g shot 00-boot
g key esc; sleep 5
g key ret; sleep 5
g shot 01-after-wizard
console 6 15
g shot 02-console
pouchfind || { log "!! no data disk drive"; s5; exit 2; }
[ "$PDRV" = D ] || { log "!! the data disk is $PDRV, not D: -- the rows below type D:"; s5; exit 2; }

# D0: what the console sees on the data disk
cmd dir.txt "dir D:\\" 60
sleep 2
g shot 03-after-dir

L0=$(lines)
cmd rtl8125.txt "D:\\rootdev.exe ROOT\\RTL8125TST D:\\netrtl8125t.inf" 120
waitre "RTL8125: registered with NDIS" 90 $L0
waitre "RTL8125: (no register|unexpected|initialization failed|register window)" 60 $L0
sleep 5
g shot 04-after-rtl8125

L1=$(lines)
cmd iwlbet.txt "D:\\rootdev.exe ROOT\\IWLBETST D:\\netiwlbet.inf" 120
waitre "IWLBE: (no register window|unexpected PCI|initialization failed)" 90 $L1
sleep 5
g shot 05-after-iwlbe

L2=$(lines)
g type "D:\\wlanapi_apitest.exe > D:\\wlanapi.txt 2>&1"; g key ret
log "typed: wlanapi_apitest.exe"
for i in $(seq 1 300); do
    if pouch_text wlanapi.txt 2>/dev/null | grep -aq "tests executed"; then break; fi
    sleep 2
done
log "wlanapi apitest after about $((i * 2)) s: $(pouch_text wlanapi.txt 2>/dev/null | tr '\n' ' ' | grep -ao 'Tests executed:.*' | cut -c1-200)"
sleep 5
g shot 06-after-apitest
s5
