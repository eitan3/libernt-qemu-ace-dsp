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
