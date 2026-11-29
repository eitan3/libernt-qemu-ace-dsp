#!/bin/bash
# WIFI-4: the build gate summaries from the raw ninja logs of /tmp/wifi4 (one block per gate).
set -u
E=<home>/Projects/LiberNT-IntelDSP-plan/qemu-ace-dsp/evidence/2026-11-29-wifi4
W=/tmp/wifi4
{
for tag in baseline b1 b6a b6b b6c b4 b5 b7 final; do
    L=$W/build-$tag.log
    [ -f "$L" ] || continue
    echo "== build gate $tag: $(grep -c 'Building C object' "$L") compile steps, $(grep -c 'Linking' "$L") link steps, warnings $(grep -c 'warning:' "$L"), errors $(grep -c 'error:' "$L"); linked: $(grep 'Linking' "$L" | sed 's/.* //' | xargs -n1 basename | tr '\n' ' ')"
    grep 'warning:\|error:' "$L" | head -5
done
} | sed 's#<home>#<home>#g' > "$E/host/build-gates.txt"
cat "$E/host/build-gates.txt"
