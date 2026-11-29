#!/bin/bash
# WIFI-7: mirror the flat reference copies as the include tree the reference headers expect
# (fw/api/x.h, fw/file.h, iwl-config.h, ...), so a host program can include them unchanged.
set -u
R=<home>/Projects/LiberNT-IntelDSP-plan/refs/net
P=linux-drivers_net_wireless_intel_iwlwifi_
M=/tmp/wifi7/ref
rm -rf "$M"; mkdir -p "$M/fw/api"
cd "$R" || exit 2
for f in ${P}fw_api_*.h; do
    n=${f#${P}fw_api_}
    ln -s "$R/$f" "$M/fw/api/$n"
done
for f in ${P}fw_*.h; do
    n=${f#${P}fw_}
    [ -e "$M/fw/api/${f#${P}fw_api_}" ] && continue
    ln -s "$R/$f" "$M/fw/$n"
done
for f in ${P}iwl-*.h ${P}mvm_constants.h ${P}mvm_mvm.h; do
    n=${f#${P}}
    ln -s "$R/$f" "$M/$n"
done
ls -la "$M" "$M/fw" | head -40
