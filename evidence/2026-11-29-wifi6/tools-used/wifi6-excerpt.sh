#!/bin/bash
# Pull the two log windows that evidence the two failing apitests out of the WIFI-2 apitest
# boot's serial log, redacting the VM's PnP instance GUIDs and MAC addresses.
set -e
SRC=<plan-repo>/evidence/2026-11-28-wifi2/vm/apitests/serial.log
OUT=<plan-repo>/evidence/2026-11-29-wifi6/logs/serial-excerpts.txt
red() { sed -E 's/\{[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\}/{guid}/g; s/[0-9a-f]{2}:[0-9a-f]{2}:[0-9a-f]{2}:[0-9a-f]{2}:[0-9a-f]{2}:[0-9a-f]{2}/xx:xx:xx:xx:xx:xx/g'; }
{
  echo "# Serial log excerpts, WIFI-2 apitest boot (evidence/2026-11-28-wifi2/vm/apitests/serial.log)"
  echo "# GUIDs and MAC addresses redacted. Kernel time in seconds.milliseconds."
  echo
  echo "## Window 1: WlanAutoSwitch (serial.log lines 147-172). Interface ready at 1137.2;"
  echo "##   arrival scan 1137.25; auto-config scan 1148.91; auto-connect (ReactOS-Roam) 1149.41 = t0;"
  echo "##   the test's WlanDisconnect 1149.94; then NO OID_DOT11_SCAN_REQUEST until the adapter is"
  echo "##   removed at 1177.2 (the 30 s throttle expires at t0+30 = 1179.4; the 60 s tick would be ~1199)."
  echo
  sed -n '147,172p' "$SRC" | grep -a -v '^\s*$' | red
  echo
  echo "## Window 2: WlanReconnectAfterLostRoam (serial.log lines 441-451). The connect job and the"
  echo "##   roam-lost job share the timestamp 2043.335017 although the roam was scheduled +1000 ms."
  echo
  sed -n '441,451p' "$SRC" | grep -a -v '^\s*$' | red
  echo
  echo "## Window 3: the same connect job for WlanConnectionRecovery's ReactOS-Roam (serial.log lines 155-167):"
  echo "##   identical collapse (connect and 'roam, first attempt fails' at 1149.468803); that test passes"
  echo "##   only because the fake roam ends connected."
  echo
  sed -n '155,167p' "$SRC" | grep -a -v '^\s*$' | red
} > "$OUT"
wc -l "$OUT"
grep -c "{guid}\|xx:xx" "$OUT"
