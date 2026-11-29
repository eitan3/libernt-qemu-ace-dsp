#!/bin/bash
# setup-tools.sh -- this round's tools: the 6c round's vmcommon.sh and mkqcow2.py with the paths
# changed (tools, live-log root, data disk), a pouch with the rebuilt SystemSettings.exe, the
# service and drivers as the tree has them (6c's binaries), the IHV helper and the devnode helper,
# and a fresh qcow2 overlay over image #6's VHD.
set -eu
mkdir -p /tmp/wifi6d/tools /tmp/wifi6d/pouch /tmp/wifi6d/ev
sed -e 's#^T=/tmp/wifi6c/tools#T=/tmp/wifi6d/tools#' -e 's#^EV=/tmp/wifi6c/ev/\$RUN#EV=/tmp/wifi6d/ev/$RUN#' \
    -e 's#/tmp/wifi6c/pouch/\$RUN.img#/tmp/wifi6d/pouch/$RUN.img#' /tmp/wifi6c/tools/vmcommon.sh > /tmp/wifi6d/tools/vmcommon.sh
cp /tmp/wifi6c/tools/mkqcow2.py /tmp/wifi6d/tools/
cat > /tmp/wifi6d/tools/make-pouch.sh <<'EOM'
#!/bin/bash
# make-pouch.sh -- the data disk of the WIFI-6d round: the rebuilt SystemSettings.exe, the service
# and the drivers as the tree has them (the 6c binaries), the IHV helper (ihvcmd.exe), the WIFI-2
# devnode helper, and a marker file.
set -eu
OUT="${1:?usage: make-pouch.sh <out.img>}"
O=<home>/Projects/LiberNT/output-Clang-amd64-debug
W=$(mktemp -d /tmp/wifi6d/pouch.XXXXXX); trap 'rm -rf "$W"' EXIT
OFF=63; SECT=65536
mkfs.vfat -C "$W/part.img" -n WIFI6D -s 4 $((SECT / 2)) > "$W/mkfs.out" 2>&1
mcopy -i "$W/part.img" "$O/base/applications/systemsettings/SystemSettings.exe" "$O/base/services/wlansvc/wlansvc.exe" "$O/drivers/network/dd/vwifi/vwifi.sys" "$O/drivers/network/nwifi/nwifi.sys" ::/
mcopy -i "$W/part.img" /tmp/wifi6d/ihvcmd.exe /tmp/wifi2/pouch/rootdev.exe ::/
printf "wifi6d pouch: the data disk of this VM\n" > "$W/pouch.tag"
mcopy -i "$W/part.img" "$W/pouch.tag" ::/
[ "$(mdir -i "$W/part.img" ::/ | grep -c 'pouch    tag')" = 1 ]
truncate -s $(( (OFF + SECT) * 512 )) "$OUT"
sfdisk -q "$OUT" > "$W/sfdisk.out" 2>&1 <<EOT
label: dos
start=$OFF, size=$SECT, type=6
EOT
dd if="$W/part.img" of="$OUT" bs=512 seek=$OFF conv=notrunc status=none
echo "== $(basename "$OUT"): $(stat -c %s "$OUT") bytes"
mdir -i "$OUT@@$((OFF * 512))" ::
EOM
chmod +x /tmp/wifi6d/tools/make-pouch.sh
cd <home>/Projects/LiberNT-IntelDSP-plan/qemu-ace-dsp
[ -e disk/wifi6d.qcow2 ] && rm disk/wifi6d.qcow2
python3 /tmp/wifi6d/tools/mkqcow2.py disk/wifi6d.qcow2 <home>/libernt-build-logs/test-network-be200-079bbab4002/LiberNT.vhd 85899345920
ls -la disk/wifi6d.qcow2
sha256sum <home>/Projects/LiberNT/output-Clang-amd64-debug/base/applications/systemsettings/SystemSettings.exe <home>/Projects/LiberNT/output-Clang-amd64-debug/base/services/wlansvc/wlansvc.exe <home>/Projects/LiberNT/output-Clang-amd64-debug/drivers/network/dd/vwifi/vwifi.sys /tmp/wifi6d/ihvcmd.exe | cut -c1-16,65-
