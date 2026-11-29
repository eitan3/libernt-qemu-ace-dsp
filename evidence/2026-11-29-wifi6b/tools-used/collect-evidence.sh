#!/bin/bash
# collect-evidence.sh -- the WIFI-6b evidence: the gate outputs of /tmp/wifi6b into the simulator
# repository's evidence directory, with the personal path scrubbed; the apitest outputs of the
# VM's data disk; the serial-log lines the report cites.  Nothing is pushed.
set -u
E=<home>/Projects/LiberNT-IntelDSP-plan/qemu-ace-dsp/evidence/2026-11-29-wifi6b
W=/tmp/wifi6b
C=/tmp/cppcheck-gate
P=${1:-$W/pouch/apitests-final.img}   # the data disk of the final VM run
mkdir -p "$E/host" "$E/vm/apitests" "$E/vm/baseline" "$E/tools-used"
scrub() { sed -e 's#<home>#<home>#g' -e 's#<host>#<host>#g' "$1" > "$2"; }

# the build gates: one line per log
{
for L in $W/build-c*.log; do
    echo "== $(basename $L .log): $(grep -c 'Building C object' "$L") compile steps, $(grep -c 'Linking' "$L") link steps, warnings $(grep -c 'warning:' "$L"), errors $(grep -c 'error:' "$L")"
done
} > "$E/host/build-gates.txt"
for L in $W/build-c*.log $W/host-build-*.log $W/ctest-*.txt $W/disc-mutations.txt $W/pouch-sha256.txt; do
    [ -f "$L" ] && scrub "$L" "$E/host/$(basename $L)"
done
for f in $C/kernel-base_services_wlansvc_nwifi_ioctl.c.txt $C/kernel-base_services_wlansvc_scan.c.txt \
         $C/kernel-base_services_wlansvc_connect.c.txt $C/kernel-base_services_wlansvc_rpcserver.c.txt \
         $C/kernel-drivers_network_dd_vwifi_engine.c.txt $C/kernel-drivers_network_dd_iwlbe_mlme.c.txt \
         $C/kernel-drivers_network_dd_iwlbe_oid.c.txt $C/kernel-drivers_network_dd_iwlbe_iwlbe.c.txt; do
    [ -f "$f" ] && scrub "$f" "$E/host/cppcheck-$(basename $f | sed 's/^kernel-//')"
done

# the apitest outputs: the baseline (the WIFI-2 data disk) and this round's
for t in wlanapi WlanAdapterIdentity WlanAutoSwitch WlanReconnectAfterLostRoam WlanLinkQuality WlanConnectionRecovery \
         WlanIfTableChurn WlanIhvControl WlanProfileKeyMaterial WlanScanDetachRace WlanStalledHandshake; do
    mtype -i /tmp/wifi2/pouch/apitests.img@@32256 "::/wl-$t.txt" 2>/dev/null | tr -d '\r' > "$E/vm/baseline/apitests-$t.txt"
    mtype -i "$P@@32256" "::/wl-$t.txt" 2>/dev/null | tr -d '\r' > "$E/vm/apitests/apitests-$t.txt"
done
for f in sysroot.txt dir-sys.txt copy-svc.txt dir-new.txt net-stop.txt net-start.txt; do
    mtype -i "$P@@32256" "::$f" 2>/dev/null | tr -d '\r' > "$E/vm/apitests/guest-$f"
done
scrub $W/ev/apitests-final/driver.log "$E/vm/apitests/driver.log"
cp $W/ev/apitests-final/02-after-apitests.png "$E/vm/apitests/" 2>/dev/null
cp $W/ev/apitests/02-after-apitests.png "$E/vm/apitests/02-after-apitests-run1.png" 2>/dev/null
scrub $W/ev/apitests/driver.log "$E/vm/apitests/driver-run1.log"

# the serial-log lines the report cites, with the VM's own timestamps
{
echo "== the scan after a manual disconnect and after a lost roam (WlanAutoSwitch, WlanReconnectAfterLostRoam)"
sed "s/\x1b\[[0-9;]*[A-Za-z]//g" $W/ev/apitests-final/serial.log | tr -d "\0\r" | grep -a "DISCONNECT_REQUEST\|SCAN_REQUEST\|CONNECT_REQUEST\|RESET_REQUEST" | head -40
echo
echo "== the time between a connect and the roam (the fixture's one second)"
sed "s/\x1b\[[0-9;]*[A-Za-z]//g" $W/ev/apitests-final/serial.log | tr -d "\0\r" | grep -a "connect -> assoc-start\|AP dropped the station\|roaming completed\|roaming started\|scan complete -> SCAN_CONFIRM" | head -40
echo
echo "== nwifi's view of the lost roam and the reconnect"
sed "s/\x1b\[[0-9;]*[A-Za-z]//g" $W/ev/apitests-final/serial.log | tr -d "\0\r" | grep -a "NWIFI: disassociation reason\|NWIFI: association start without\|NWIFI: refusing\|NWIFI: cannot return\|NWIFI: connect refused\|NWIFI: roaming" | head -30
} > "$E/vm/apitests/serial-excerpts.txt"
sed "s/\x1b\[[0-9;]*[A-Za-z]//g" $W/ev/apitests-final/serial.log | tr -d "\0\r" | grep -a "02:11:22:33:44:[0-9a-f][0-9a-f]" | sed -E 's/02:11:22:33:44:[0-9a-f]{2}/<bssid>/g; s/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/<guid>/g' > /dev/null

# the scripts and the commit list
for s in build-gate.sh make-pouch.sh vmcommon.sh wifi6b-apitests.sh disc-mutations.sh collect-evidence.sh run-host-tests.sh; do
    [ -f "$W/tools/$s" ] && scrub "$W/tools/$s" "$E/tools-used/$s"
done
cd <home>/Projects/LiberNT && git log --format='%h %s' 079bbab4002..HEAD > "$E/commits.txt"
ls -R "$E" | head -80
grep -rl "home/megan\|<host>" "$E" || echo "no personal paths left"
