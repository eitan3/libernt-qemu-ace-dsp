#!/bin/bash
# make-pouch.sh -- the data disk of the WIFI-6b round: the binaries rebuilt in this round (the
# service and the three drivers), the WIFI-2 devnode helper and the wlanapi apitest with the new
# WlanLinkQuality test, and a marker file.
set -eu
OUT="${1:?usage: make-pouch.sh <out.img>}"
O=<home>/Projects/LiberNT/output-Clang-amd64-debug
W=$(mktemp -d /tmp/wifi6b/pouch.XXXXXX); trap 'rm -rf "$W"' EXIT
OFF=63; SECT=65536
mkfs.vfat -C "$W/part.img" -n WIFI6B -s 4 $((SECT / 2)) > "$W/mkfs.out" 2>&1
mcopy -i "$W/part.img" "$O/base/services/wlansvc/wlansvc.exe" "$O/drivers/network/dd/vwifi/vwifi.sys" "$O/drivers/network/nwifi/nwifi.sys" "$O/drivers/network/dd/iwlbe/iwlbe.sys" ::/
mcopy -i "$W/part.img" /tmp/wifi2/pouch/rootdev.exe /tmp/wifi6b/wlanapi_apitest.exe ::/
printf "wifi6b pouch: the data disk of this VM\n" > "$W/pouch.tag"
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
