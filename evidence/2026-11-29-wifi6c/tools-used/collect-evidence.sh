#!/bin/bash
# collect-evidence.sh -- the WIFI-6c evidence: the gate outputs of /tmp/wifi6c into the simulator
# repository's evidence directory, with the personal path scrubbed; the apitest outputs of the
# VM's data disk; the serial-log lines the report cites.  Nothing is pushed.
set -u
E=<home>/Projects/LiberNT-IntelDSP-plan/qemu-ace-dsp/evidence/2026-11-29-wifi6c
W=/tmp/wifi6c
C=/tmp/cppcheck-gate
P=${1:-$W/pouch/apitests.img}   # the data disk of the VM run
R=/tmp/wifi6c/ev/${2:-apitests} # the live-log root of the VM run
mkdir -p "$E/host" "$E/vm/apitests" "$E/tools-used"
scrub() { sed -e 's#<home>#<home>#g' -e 's#<host>#<host>#g' "$1" > "$2"; }

# the build gates: one line per log
{
for L in $W/build-c1-vwifi.log $W/build-c2-svc.log $W/build-apitest.log; do
    echo "== $(basename $L .log): $(grep -c 'Building C object\|^== .*\.c$' "$L") compile steps, $(grep -c 'Linking C\|^== link' "$L") link steps, warnings $(grep -c 'warning:' "$L"), errors $(grep -c 'error:' "$L")"
done
echo "== ctest: $(grep -c 'Passed' $W/ctest-c2.txt) passed of $(grep -o '[0-9]* tests passed out of [0-9]*' $W/ctest-c2.txt)"
} > "$E/host/build-gates.txt"
for L in $W/build-c*.log $W/build-apitest.log $W/ctest-c1.txt $W/ctest-c2.txt $W/match-mutations.txt $W/ht-configure.log; do
    [ -f "$L" ] && scrub "$L" "$E/host/$(basename $L)"
done
for f in $C/kernel-base_services_wlansvc_profile.c.txt $C/kernel-base_services_wlansvc_scan.c.txt \
         $C/kernel-base_services_wlansvc_connect.c.txt $C/kernel-base_services_wlansvc_rpcserver.c.txt \
         $C/kernel-drivers_network_dd_vwifi_engine.c.txt $C/kernel-drivers_network_dd_vwifi_oid.c.txt; do
    [ -f "$f" ] && scrub "$f" "$E/host/cppcheck-$(basename $f | sed 's/^kernel-//')"
done
[ -f $W/cppcheck-apitest-hidden.txt ] && scrub $W/cppcheck-apitest-hidden.txt "$E/host/cppcheck-hidden.c.txt"

# the apitest outputs of the VM run
for t in WlanHiddenNetwork WlanNoReconnectAfterManualDisconnect WlanIhvControl WlanAutoSwitch WlanProfileKeyMaterial \
         wlanapi WlanLinkQuality WlanReconnectAfterLostRoam WlanConnectionRecovery WlanAdapterIdentity WlanIfTableChurn WlanScanDetachRace; do
    mtype -i "$P@@32256" "::/wl-$t.txt" 2>/dev/null | tr -d '\r' > "$E/vm/apitests/apitests-$t.txt"
done
for f in sysroot.txt dir-sys.txt copy-svc.txt copy-drv.txt dir-new.txt net-stop.txt net-start.txt; do
    mtype -i "$P@@32256" "::$f" 2>/dev/null | tr -d '\r' > "$E/vm/apitests/guest-$f"
done
scrub $R/driver.log "$E/vm/apitests/driver.log"
cp $R/*.png "$E/vm/apitests/" 2>/dev/null

# the serial-log lines the report cites, with the VM's own timestamps
norm() { sed "s/\x1b\[[0-9;]*[A-Za-z]//g" "$R/serial.log" | tr -d "\0\r"; }
{
echo "== the hidden BSS: the IHV command, the scans (broadcast and directed), the probe answer, the connect"
norm | grep -a "IHV command\|scan complete -> SCAN_CONFIRM\|hidden BSS\|directed probe\|connect: no matching BSS\|connect -> assoc-start" | head -40
echo
echo "== the OID sequence around the hidden connect (SCAN_REQUEST / DESIRED / CONNECT / DISCONNECT)"
norm | grep -a "OID_DOT11_SCAN_REQUEST\|OID_DOT11_CONNECT_REQUEST\|OID_DOT11_DISCONNECT_REQUEST\|NWIFI: connect request rejected\|NWIFI: auth" | head -40
} > "$E/vm/apitests/serial-excerpts.txt"

# the scripts and the commit list
for s in build-gate.sh build-apitest.sh make-pouch.sh mkqcow2.py vmcommon.sh wifi6c-apitests.sh match-mutations.sh collect-evidence.sh; do
    [ -f "$W/tools/$s" ] && scrub "$W/tools/$s" "$E/tools-used/$s"
done
cd <home>/Projects/LiberNT && git log --format='%h %s' b2e37e48bed..HEAD > "$E/commits.txt"
ls -R "$E" | head -60
grep -rl "home/megan\|<host>" "$E" || echo "no personal paths left"
