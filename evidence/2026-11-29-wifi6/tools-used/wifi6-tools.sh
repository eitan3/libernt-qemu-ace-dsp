#!/bin/bash
# Summarise the three Wi-Fi command-line tools: size, wlanapi calls, subcommand strings.
cd <libernt-checkout>/base/applications || exit 1
for f in network/wlanconf/wlanconf.c network/wlanscan/wlanscan.c bench/wlanconn/wlanconn.c; do
  echo "== $f ($(wc -l < "$f") lines)"
  grep -o 'Wlan[A-Z][A-Za-z0-9]*' "$f" | sort | uniq -c | tr '\n' ' '
  echo
  grep -n -i 'usage\|wstring\|wcscmp\|_wcsicmp' "$f" | head -14 | cut -c1-130
done
