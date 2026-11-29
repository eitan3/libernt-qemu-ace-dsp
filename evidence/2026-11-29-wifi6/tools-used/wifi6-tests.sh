#!/bin/bash
# Which wlanapi does each apitest exercise (coverage map for the feature table).
cd <libernt-checkout>/modules/rostests/apitests/wlanapi || exit 1
cat testlist.c | grep -o 'Wlan[A-Za-z0-9]*' | sort -u | tr '\n' ' '
echo
for f in adapter.c iftable.c ihv.c profilekey.c scanrace.c wlanapi.c; do
  echo "== $f ($(grep -c 'ok(' "$f") oks): $(grep -o 'Wlan[A-Z][A-Za-z0-9]*' "$f" | sort -u | tr '\n' ' ')"
done
echo "== unittests/nwifi:"
cd ../../../unittests/nwifi && grep -o 'Rtl[A-Za-z0-9]*\|Nwifi[A-Za-z0-9]*' RxFrame.c | sort -u | tr '\n' ' '
echo
