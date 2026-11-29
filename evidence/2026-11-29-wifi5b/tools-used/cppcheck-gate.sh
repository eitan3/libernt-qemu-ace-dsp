#!/bin/bash
# WIFI-4 cppcheck gate on the touched C units (kernel units through the build's compile database,
# host units through the host-test build's), with the gate script's define set.
set -u
G=<home>/libernt-build-logs/tools/cppcheck-gate.sh
TAG=${1:-final}; shift
mkdir -p /tmp/wifi4
for f in "$@"; do
    case "$f" in
        submodules/*) mode=host ;;
        *) mode=kernel ;;
    esac
    echo "=== $f ($mode)"
    W=/tmp/cppcheck-gate HT=/tmp/ht-e1a bash "$G" "$mode" "$f" 2>&1 | tee "/tmp/wifi4/cppcheck-$TAG-$(basename "$f").txt" | grep -E "findings|cppcheck errors|^rc=|rc=" | head -3
done
