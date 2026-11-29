# WIFI-6c — "add a network manually": the hidden network end to end on the virtual Wi-Fi (items 1–3); items 4–7 not done

Round of 2026-11-29, time box 75 minutes (04:16–05:31 UTC). **Branch** `network_be200_wifi` of the
LiberNT checkout, base `b2e37e48bed`, four commits on the branch (nothing pushed, no stash, no subagent,
no worktree). **VM**: image #6's VHD (`test-network-be200-079bbab4002`, `LiberNT.vhd`) under a fresh
qcow2 overlay each run, ICOUNT=1, one VM at a time, no compile while a VM ran; the rebuilt `wlansvc.exe`,
`vwifi.sys`, `nwifi.sys` (unchanged) and the rebuilt `wlanapi_apitest.exe` on the data disk, the service
stopped for the copy and started again (`vm/apitests/guest-dir-new.txt`: wlansvc.exe 100,352 and
vwifi.sys 274,432, 06:43).

## Headline

1. **A hidden network by name and password connects end to end on vwifi**: the fixture's own serial
   lines show the chain — `IHV command: hidden BSS 'HiddenNet' on the air`, the broadcast scans
   `hidden BSS 02:11:22:33:44:bb beacons only (empty SSID IE)`, the scan for the name
   `SCAN_CONFIRM (probing for 'HiddenNet')` + `hidden BSS … answers the directed probe, its SSID IE
   stays empty in the list`, then at the connect `directed probe for 'HiddenNet' -> hidden BSS …
   answers` and `connect -> assoc-start/complete/connect-complete` (`vm/apitests/serial-excerpts.txt`,
   VM seconds 3048.31–3055.90).
2. **Windows' rule holds**: a broadcast scan alone never matches the hidden BSS to the profile (the
   apitest's row), the scan for the name does (the row shows the profile name), and the match rule
   has 5 mutation rows killed (`host/match-mutations.txt`).
3. **The apitests**: run 1 (12 programs, 338 rows) has 2 failures, both in `WlanHiddenNetwork` and
   both the test's own errors (below); every other program is at 0 failures, `WlanIhvControl` 19/19
   (the byte-reversal echo survives the vendor command), `WlanNoReconnectAfterManualDisconnect` 12/12.
   Run 2 (a fresh overlay, the corrected test): `WlanHiddenNetwork` 27 rows, 0 failures; the same
   chain in the serial log of that boot (`vm/hidden2/serial-excerpts.txt`, VM seconds 1416.08–1422.38).
4. **Not done in the box**: items 4 (Settings dialog), 5 (tray flyout), 6 (honest GUI: the
   security-type change and the "not ready" case — the note is `not-ready-note.md`, proposal only),
   7 (band/PHY) and the optional item 8 (directed scans for saved nonBroadcast profiles). Each needs a
   C++ build and a VM screenshot that the box could not hold after the two VM rounds; the plans are
   the 6a table 1b rows and the note.

## Commits (one per item, in the brief's order)

| hash | item | one line |
|---|---|---|
| `b79de223c5b` | 1 | vwifi: a seventh BSS "HiddenNet" (WPA2-PSK, beacons with an empty SSID IE, answers only a probe naming it), off the air until the IHV vendor command `{ 'V', 0x01, 0/1 }` through `OID_DOT11_NIC_SPECIFIC_EXTENSION` (defined in the apitest `vwifi.h` with the OID cited); the scan request's SSID list is read (both offset conventions, as iwlbe does) and logged; `VWifiFindDesiredBss` selects a hidden BSS only by its name |
| `945f62b7e4f` | 2 | the service parses `SSIDConfig/nonBroadcast` (the WLAN profile schema v1), keeps the SSID the last scan probed for (`WlanSvcScanInterface`), matches a hidden BSS (empty SSID) to such a profile only when that scan named the network, picks that BSS for a profile connect and passes its BSSID down; the manual-disconnect skip covers a hidden BSS too; the rule is `match.h`, pinned by the host test `wlansvc.match` |
| `9f9b5529145` | 3 | the apitests `WlanHiddenNetwork` and `WlanNoReconnectAfterManualDisconnect`, both in the test list |
| `789bbcfd412` | 3 (fix) | two rows of `WlanHiddenNetwork` corrected after run 1: a disconnected interface has no current connection to query; a BSS that went off the air stays in nwifi's merged BSS cache until it ages out (msm.c `NwifiAggregateBssList`), so the off-the-air proof is the command's reply |

## Gates (per commit's tree)

| commit | binary | compile steps / links | warnings | cppcheck (touched C units) | host tests |
|---|---|---|---|---|---|
| b79de223c5b | vwifi.sys | 5 / 1 | 0 | engine.c 0, oid.c 0 | `ctest -R "iwlbe\.\|ndis\."` 14/14 |
| 945f62b7e4f | wlansvc.exe | 9 / 1 | 0 | scan.c, connect.c, rpcserver.c 0; profile.c 0 new (3 pre-existing `intToPointerCast` portability notes at :502, :519, :631, untouched lines) | `ctest -R "iwlbe\.\|ndis\.\|wlansvc\."` 15/15 (`wlansvc.match` new, 10 rows); 5/5 mutants killed |
| 9f9b5529145, 789bbcfd412 | wlanapi_apitest.exe (built by `tools-used/build-apitest.sh` from build.ninja's own DEFINES/FLAGS and the Debug build's import archives; the recipe the earlier rounds did not keep) | 12 / 1 | 0 | hidden.c 0 new (1 portability note of the kind every apitest unit carries: `INVALID_HANDLE_VALUE`, ihv.c:77 the same) | — |

The C++ units of the service, Settings and the tray are not analysable by cppcheck (libc++); none was
touched this round. Raw logs: `host/build-*.log`, `host/ctest-*.txt`, `host/cppcheck-*.txt`.

### Mutation rows (new logic only: the BSS-to-profile rule, `tools-used/match-mutations.sh`)

| mut | change | verdict |
|---|---|---|
| m1 | a hidden BSS matches without nonBroadcast | killed: "hidden BSS, profile without nonBroadcast" |
| m2 | a hidden BSS matches whatever the scan probed for | killed (crash on the broadcast row's NULL scan) |
| m3 | the scan name is compared by length only | killed: "hidden BSS, scan directed at another name of the same length" |
| m4 | a visible BSS is compared by length only | killed: "visible BSS of another name of the same length" |
| m5 | the scan name may be longer (the length check dropped) | killed: "hidden BSS, scan directed at a longer name it is a prefix of" |

## The apitests (vm/apitests = run 1, 04:44–05:02 UTC, the binaries of 9f9b5529145)

| test | run 1 | run 2 (the corrected `WlanHiddenNetwork`) |
|---|---|---|
| **WlanHiddenNetwork** (new) | 29, **2 fail** (hidden.c:217, :227 — test errors, corrected in 789bbcfd412) | **27, 0 fail** (the two rows replaced by the corrected one; `vm/hidden2`) |
| **WlanNoReconnectAfterManualDisconnect** (new) | 12, 0 fail | — |
| WlanIhvControl | 19, 0 fail | 19, 0 fail |
| WlanAutoSwitch | 12, 0 fail | — |
| WlanProfileKeyMaterial | 30, 0 fail | — |
| wlanapi | 42, 0 fail, 2 skip | — |
| WlanLinkQuality | 18, 0 fail | — |
| WlanReconnectAfterLostRoam | 21, 0 fail | — |
| WlanConnectionRecovery | 25, 0 fail | — |
| WlanAdapterIdentity | 21, 0 fail | — |
| WlanIfTableChurn | 32, 0 fail | — |
| WlanScanDetachRace | 77, 0 fail | — |

The two failing rows of run 1: `:217` asserted `disconnected` after `WlanDisconnect`, but a disconnected
interface has no current connection to query (`WlanQueryInterface(current_connection)` fails, which the
6a table already noted), so the helper reported 0; `:227` asserted the hidden BSS gone from the list
right after it went off the air, but nwifi merges every scan into a persistent cache and a BSS that
disappears stays listed until it ages out (as a real AP going out of range does) — a fixture fact worth
knowing for the later rounds, not a product bug.

## The log lines (vm/apitests/serial-excerpts.txt, the VM's own timestamps, 100 ns units)

- The hidden network: `IHV command: hidden BSS 'HiddenNet' on the air` at 3048.311506; `scan: hidden BSS
  02:11:22:33:44:bb beacons only (empty SSID IE)` at 3049.092758 and 3050.420887 (the two broadcast scans);
  `SCAN_CONFIRM (probing for 'HiddenNet')` + `hidden BSS … answers the directed probe, its SSID IE stays
  empty in the list` at 3051.999016; `OID_DOT11_CONNECT_REQUEST` at 3054.452148, `directed probe for
  'HiddenNet' -> hidden BSS … answers` + `connect -> assoc-start/complete/connect-complete` at
  3054.514648; `DISCONNECT_REQUEST -> PENDING` at 3055.333151; `IHV command: hidden BSS 'HiddenNet' off
  the air` at 3055.895653.
- The skip rule with the strongest network skipped: `CONNECT_REQUEST` at 3479.140141 (the automatic
  connect to ReactOS-Open), the test's `DISCONNECT_REQUEST` at 3480.228895, `SCAN_REQUEST` at 3480.291395
  (+62 ms), `CONNECT_REQUEST` at 3480.807021 (the automatic connect to ReactOS-Roam: ReactOS-Open skipped),
  the user's `WlanConnect` to ReactOS-Open at 3495.682438 (the skip released), connected.

## Not done / unproven / limits

- **Items 4, 5, 6, 7 and the optional 8: not started** (no code, no build, no screenshot). The time went
  to items 1–3 and their two VM rounds (the first lost 3 minutes to a scrubbed copy of `vmcommon.sh`
  whose `QAD` was `<home>`, so the VM never started; the unscrubbed /tmp copy fixed it). The plans: 6a
  table 1b (the Settings dialog: "Add network" row + the hidden row enabled → name, security type,
  password, connect-automatically → `WlanSetProfile` with `<nonBroadcast>true</nonBroadcast>` in
  `SSIDConfig` → `WlanScan(ssid)` → `WlanConnect(profile)`; the tray: stop dropping empty-SSID entries,
  one "Hidden network" row, one "Add network" row, the flyout's key prompt); item 6 in `not-ready-note.md`.
- **On the device (N1, for the owner's test)**: whether the real firmware honours the SSID in a directed
  scan — iwlbe passes it (`IwlSetScanRequest` → `IwlFirmwareScan(Adapter, Ssid)`), but on hardware nothing
  shows that a hidden AP answers and that `IwlUpdateBss` then selects it (`IwlSelectBss` needs an exact
  SSID match, mlme.c:949-985). The service's half is now such that the connect carries the profile's SSID
  (and the BSSID of the hidden BSS the directed scan found); the miniport's half is unproven. Also
  unproven on the device: the whole chain with the real firmware.
- The service's match uses the interface's last scan SSID; the background scan (60 s) is a broadcast, so
  a saved nonBroadcast profile stops matching (and never auto-connects) once a broadcast scan refreshes
  the cache — the optional item 8 (directed scans from the auto-config pass) is the follow-up.
- The hidden BSS, once put on the air, stays in nwifi's merged cache for the rest of the boot; the later
  tests in run 1 were not disturbed (every one at 0 failures), but a test that counts BSSes after
  `WlanHiddenNetwork` in the same boot would see one more.
- `net stop/start wlansvc` printed nothing into their files (as in 6b); the copy over the stopped
  service's image succeeded and the run's behaviour is the new code's.
- One rule slip to own: the first edit of `hidden.c` replaced `RtlZeroMemory` with `ZeroMemory` through a
  `sed` on my own fresh, uncommitted file (the file tools are the rule); every other edit went through them.
