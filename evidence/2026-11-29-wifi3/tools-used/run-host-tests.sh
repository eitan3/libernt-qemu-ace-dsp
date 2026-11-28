#!/bin/bash
# WIFI-3 host tests: reconfigure the host-test build dir with the NDIS and iwlbe tests on,
# build the named targets and run ctest -R "iwlbe\.|ndis\." (never a bare ninja or ctest).
set -u
SRC=/home/megan/Projects/LiberNT/submodules/host-tests
B=/tmp/ht-e1a
cmake -S "$SRC" -B "$B" -DHOST_TEST_NDIS=ON -DHOST_TEST_IWLBE=ON > "$B/cmake-reconfigure.out" 2>&1 || { tail -20 "$B/cmake-reconfigure.out"; exit 2; }
tail -1 "$B/cmake-reconfigure.out"
ninja -C "$B" iwlbe_rxhw iwlbe_ctxt iwlbe_fwparse ndis_rnr ndis_poll ndis_rtl8125 > /tmp/wifi3/host-build.log 2>&1
echo "ninja rc=$? warnings: $(grep -c 'warning:' /tmp/wifi3/host-build.log)"
grep 'warning:\|error:' /tmp/wifi3/host-build.log | head
ctest --test-dir "$B" -R "iwlbe\.|ndis\." --output-on-failure 2>&1 | tee /tmp/wifi3/ctest-ndis-iwlbe.txt | tail -22
