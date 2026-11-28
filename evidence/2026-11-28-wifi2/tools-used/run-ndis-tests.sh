#!/bin/bash
# Host tests for Phase 2: reconfigure the host-test build dir with the NDIS tests on, run the named tests.
set -u
SRC=<home>/Projects/LiberNT/submodules/host-tests
B=/tmp/ht-e1a
cd "$B" || exit 2
cmake -S "$SRC" -B "$B" -DHOST_TEST_NDIS=ON > /tmp/ht-e1a/cmake-reconfigure.out 2>&1 || { tail -20 /tmp/ht-e1a/cmake-reconfigure.out; exit 2; }
tail -3 /tmp/ht-e1a/cmake-reconfigure.out
# build only the NDIS test executables (named targets, never a bare ninja)
ninja -C "$B" ndis_rtl8125 ndis_rnr ndis_poll 2>&1 | tail -3
echo "=== direct run of the characteristics test ==="
python3 "$SRC/ndis/miniport-characteristics-test.py" --root <home>/Projects/LiberNT --cc /usr/bin/cc
echo "exit=$?"
echo "=== ctest ndis.* ==="
ctest --test-dir "$B" -R "ndis\." --output-on-failure 2>&1 | tail -15
