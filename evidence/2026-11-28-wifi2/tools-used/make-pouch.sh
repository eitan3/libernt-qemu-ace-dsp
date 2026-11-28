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
