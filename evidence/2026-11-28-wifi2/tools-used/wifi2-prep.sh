#!/bin/bash
# wifi2-prep.sh -- the WIFI-2 round's tools: the E5-fix round's VM helpers re-pointed at this round,
# the network image's VHD, the pouch with the new drivers, the test INFs and the two guest executables,
# and a fresh first-boot overlay over the VHD. No VM here.
set -eu
QAD=<project>
IMG=<home>/libernt-build-logs/test-network-be200-cb5a06cdaec
VHD=$IMG/LiberNT.vhd
S=$QAD/evidence/2026-11-28-p5-e5fix/tools-used
T=/tmp/wifi2/tools
P=/tmp/wifi2/pouch
O=<home>/Projects/LiberNT/output-Clang-amd64-debug
mkdir -p "$T" "$P"

echo "== qemu processes by name: $(ps -eo comm | grep -c '^qemu-system' || true)"
python3 - "$VHD" <<'EOF'
import struct, sys
f = open(sys.argv[1], 'rb'); f.seek(-512, 2); t = f.read(512)
print('== VHD footer: cookie', t[:8], 'original', struct.unpack('>Q', t[40:48])[0], 'current', struct.unpack('>Q', t[48:56])[0])
EOF

cp "$S/mkqcow2.py" "$T/"
cp "$S/vmcommon.sh" "$T/vmcommon.sh"
sed -i -e 's|^QAD=<project>$|QAD='"$QAD"'|' \
       -e 's|^IMG="\${IMG:-<home>/libernt-build-logs/test-audio-p5final-486b024c9b1}"$|IMG="${IMG:-'"$IMG"'}"|' \
       -e 's|^T=/tmp/e5fix/tools$|T=/tmp/wifi2/tools|' \
       -e 's|^OVERLAY="\${OVERLAY:-e5fix-firstboot}"$|OVERLAY="${OVERLAY:-wifi2-firstboot}"|' \
       -e 's|^EV=/tmp/e5fix/ev/\$RUN$|EV=/tmp/wifi2/ev/$RUN|' \
       -e 's|POUCH="\${POUCH-/tmp/e5fix/pouch/\$RUN.img}"|POUCH="${POUCH-/tmp/wifi2/pouch/$RUN.img}"|' \
       -e 's|HDA=ace|HDA=none|' \
       "$T/vmcommon.sh"
echo "== vmcommon.sh re-pointed:"; grep -n -E '^QAD=|^IMG=|^T=|^OVERLAY=|^EV=|^POUCH=|HDA=' "$T/vmcommon.sh"

# the pouch: a FAT16 data disk with the new drivers, the test INFs, the helper, the apitest
cat > "$T/make-pouch.sh" <<'EOF'
#!/bin/bash
# make-pouch.sh -- the data disk of the WIFI-2 round: the two drivers built in this round, the two
# test-only INFs, the devnode helper and the wlanapi apitest, and a marker file.
set -eu
OUT="${1:?usage: make-pouch.sh <out.img>}"
O=<home>/Projects/LiberNT/output-Clang-amd64-debug
W=$(mktemp -d /tmp/wifi2/pouch.XXXXXX); trap 'rm -rf "$W"' EXIT
OFF=63; SECT=65536
mkfs.vfat -C "$W/part.img" -n WIFI2 -s 4 $((SECT / 2)) > "$W/mkfs.out" 2>&1
mcopy -i "$W/part.img" "$O/drivers/network/dd/rtl8125/rtl8125.sys" "$O/drivers/network/dd/iwlbe/iwlbe.sys" ::/
mcopy -i "$W/part.img" /tmp/wifi2/overlay/netrtl8125t.inf /tmp/wifi2/overlay/netiwlbet.inf ::/
mcopy -i "$W/part.img" /tmp/wifi2/pouch/rootdev.exe /tmp/wifi2/pouch/wlanapi_apitest.exe ::/
printf "wifi2 pouch: the data disk of this VM\n" > "$W/pouch.tag"
mcopy -i "$W/part.img" "$W/pouch.tag" ::/
[ "$(mdir -i "$W/part.img" ::/ | grep -c 'pouch    tag')" = 1 ]
truncate -s $(( (OFF + SECT) * 512 )) "$OUT"
sfdisk -q "$OUT" > "$W/sfdisk.out" 2>&1 <<EOM
label: dos
start=$OFF, size=$SECT, type=6
EOM
dd if="$W/part.img" of="$OUT" bs=512 seek=$OFF conv=notrunc status=none
echo "== $(basename "$OUT"): $(stat -c %s "$OUT") bytes"
mdir -i "$OUT@@$((OFF * 512))" ::
EOF
rm -f "$P/rows.img"
bash "$T/make-pouch.sh" "$P/rows.img"

# a fresh first-boot overlay over the network image's VHD
rm -f "$QAD/disk/wifi2-firstboot.qcow2"
python3 "$T/mkqcow2.py" "$QAD/disk/wifi2-firstboot.qcow2" "$VHD" 85899345920
ls -la "$QAD/disk/wifi2-firstboot.qcow2"
cd "$QAD" && (git check-ignore -q disk/wifi2-firstboot.qcow2 && echo "disk/wifi2-firstboot.qcow2 is ignored by git" || echo "!! the overlay is NOT ignored")
echo "== image identity:"; head -4 "$IMG/PROVENANCE.txt"
echo "== the drivers on the pouch against the build:"
sha256sum "$O/drivers/network/dd/rtl8125/rtl8125.sys" "$O/drivers/network/dd/iwlbe/iwlbe.sys" /tmp/wifi2/pouch/rootdev.exe /tmp/wifi2/pouch/wlanapi_apitest.exe | cut -c1-16,65-
