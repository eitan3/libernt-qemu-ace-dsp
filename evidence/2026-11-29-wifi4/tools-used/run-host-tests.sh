#!/bin/bash
# WIFI-4 host tests: reconfigure the host-test build dir with the NDIS and iwlbe tests on,
# build the named targets and run ctest -R "iwlbe\.|ndis\." (never a bare ninja or ctest).
set -u
SRC=<home>/Projects/LiberNT/submodules/host-tests
B=/tmp/ht-e1a
TAG=${1:-final}
mkdir -p /tmp/wifi4
cmake -S "$SRC" -B "$B" -DHOST_TEST_NDIS=ON -DHOST_TEST_IWLBE=ON > "$B/cmake-reconfigure.out" 2>&1 || { tail -20 "$B/cmake-reconfigure.out"; exit 2; }
tail -1 "$B/cmake-reconfigure.out"
ninja -C "$B" iwlbe_bus iwlbe_ctxt iwlbe_fwparse ndis_rnr ndis_poll ndis_rtl8125 > /tmp/wifi4/host-build-$TAG.log 2>&1
rc=$?
echo "ninja rc=$rc warnings: $(grep -c 'warning:' /tmp/wifi4/host-build-$TAG.log)"
grep 'warning:\|error:' /tmp/wifi4/host-build-$TAG.log | head
ctest --test-dir "$B" -R "iwlbe\.|ndis\." --output-on-failure > /tmp/wifi4/ctest-$TAG.txt 2>&1
echo "ctest rc=$?"
grep -E "tests passed|tests failed|Passed|Failed|\*\*\*" /tmp/wifi4/ctest-$TAG.txt | tail -16
exit $rc
