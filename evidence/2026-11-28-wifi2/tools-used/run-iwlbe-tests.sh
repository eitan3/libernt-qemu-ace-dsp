#!/bin/bash
# Reconfigure the host-test build dir for the iwlbe tests, build and run them (named targets / ctest -R).
set -u
SRC=<home>/Projects/LiberNT/submodules/host-tests
B=/tmp/ht-e1a
cmake -S "$SRC" -B "$B" -DHOST_TEST_NDIS=ON -DHOST_TEST_IWLBE=ON > "$B/cmake-reconfigure.out" 2>&1 || { tail -20 "$B/cmake-reconfigure.out"; exit 2; }
tail -2 "$B/cmake-reconfigure.out"
ninja -C "$B" ${TARGETS:-iwlbe_rxhw} 2>&1 | grep -v "^\[" | head -20
ninja -C "$B" ${TARGETS:-iwlbe_rxhw} > /dev/null 2>&1; echo "ninja rc=$?"
ctest --test-dir "$B" -R "${REGEX:-iwlbe\.}" --output-on-failure 2>&1 | tail -${TAIL:-14}
