#!/bin/bash
# wifi6d-settings2.sh -- the WIFI-6d Settings proof, second attempt: image #6 has no vwifi devnode
# (the 6c apitests created theirs), so the helper makes one (ihvcmd devnode: the apitest's
# InstallVwifi) after the 6c vwifi.sys is put in place by a rename (the plain copy was denied), and
# then the dialog: HiddenNet and its key, the connect, the list.
set -u
RUN=${RUN:-settings2}
OVERLAY=${OVERLAY:-wifi6d}
. /tmp/wifi6d/tools/vmcommon.sh
start_vm

sleep 100
g shot 00-boot
g key esc; sleep 5
g key ret; sleep 5
g shot 01-after-wizard
console 6 15
pouchfind || { log "!! no data disk drive"; s5; exit 2; }
D=$PDRV
cmd net-stop.txt "net stop wlansvc"
cmd copy-app.txt "copy /y $D:\\SystemSettings.exe %SystemRoot%\\system32\\SystemSettings.exe"
cmd copy-svc.txt "copy /y $D:\\wlansvc.exe %SystemRoot%\\system32\\wlansvc.exe"
cmd copy-drv.txt "cd /d %SystemRoot%\\system32\\drivers && ren vwifi.sys vwifi.old && copy /y $D:\\vwifi.sys vwifi.sys && dir vwifi*.sys"
cmd net-start.txt "net start wlansvc"
cmd dir-new.txt "dir %SystemRoot%\\system32\\SystemSettings.exe %SystemRoot%\\system32\\wlansvc.exe %SystemRoot%\\system32\\drivers\\vwifi.sys"
cmd devnode.txt "$D:\\ihvcmd.exe devnode"
sleep 15
cmd scan0.txt "wlanscan"
cmd ihv-on.txt "$D:\\ihvcmd.exe on"
sleep 3

# the Wi-Fi page, the dialog and the network
g type "start systemsettings.exe ms-settings:network-wifi"; g key ret; sleep 30
g shot 02-wifi-page
g key tab; g key tab; g key tab; g key tab; sleep 3
g shot 03-tab4
g key spc; sleep 8
g shot 04-dialog
g type "HiddenNet"; sleep 3
g key tab; sleep 2
g key tab; sleep 2
g type "    cccccccc    "; sleep 3
g shot 05-dialog-filled
g key tab; sleep 2
g key tab; sleep 2
g shot 06-before-ok
g key ret; sleep 30
g shot 07-after-connect
sleep 5
g shot 08-list
cmd scan1.txt "wlanscan"
sleep 2
s5
