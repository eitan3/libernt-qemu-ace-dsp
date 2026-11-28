#!/bin/bash
# WIFI-2 cppcheck gate: the --probe proof, then every touched C unit.
set -u
T=<home>/libernt-build-logs/tools
OUT=/tmp/wifi2
mkdir -p "$OUT"
echo "=== probe: is the analysis live with -D__cdecl= ?"
W=$OUT/cppcheck-gate bash "$T/cppcheck-gate.sh" --probe drivers/network/dd/iwlbe/fwparse.c 2>&1 | tee "$OUT/cppcheck-probe.txt"
echo
echo "=== kernel units (the build's compile database)"
W=$OUT/cppcheck-gate bash "$T/cppcheck-gate.sh" kernel drivers/network/dd/iwlbe/trans.c drivers/network/dd/iwlbe/ucode.c drivers/network/dd/iwlbe/fwparse.c drivers/network/dd/rtl8125/init.c drivers/usb/usbasix/usbasix.c 2>&1 | tee "$OUT/cppcheck-kernel.txt"
echo "kernel gate rc=${PIPESTATUS[0]}"
echo
echo "=== host units (the scratch host-tests build's compile database)"
W=$OUT/cppcheck-gate HT=/tmp/ht-e1a bash "$T/cppcheck-gate.sh" host submodules/host-tests/iwlbe/t_rxhw.c submodules/host-tests/iwlbe/t_ctxt.c submodules/host-tests/iwlbe/t_fwparse.c 2>&1 | tee "$OUT/cppcheck-host.txt"
echo "host gate rc=${PIPESTATUS[0]}"
