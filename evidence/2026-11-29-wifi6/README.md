# WIFI-6a — the Wi-Fi user-mode stack and GUI: what exists, what is broken, what is missing; the class-driver ↔ miniport contract (evidence/2026-11-29-wifi6)

Round of 2026-11-29. **Branch** `network_be200_wifi` of the LiberNT checkout, tip `079bbab4002`, tree
clean at the start and at the end; **read-only**: nothing edited, nothing compiled, no VM run (the
WIFI-2 apitest boot's serial log already shows both failing sequences verbatim, and a rerun could only
reproduce, not distinguish). Everything below is from reading the source at the tip and the WIFI-2 logs.

## Headline

1. **The owner's example, "add Wi-Fi manually", is a GUI gap above all.** Neither the tray flyout nor
   Settings can enter an SSID; the tray drops hidden networks outright (trayflyouts.cpp:7537) and
   Settings renders the hidden row disabled (page_network.cpp:599). The API (`WlanSetProfile` XML +
   `WlanConnect(profile)`) and the class driver already carry an SSID-only profile down to the miniport,
   and our miniport does a directed scan at connect time (mlme.c:1490). What is missing in between:
   the service never parses `<nonBroadcast>`, never matches a hidden BSS to a real-SSID profile
   (scan.c:412 compares SSID *lengths*), and therefore never auto-connects to a hidden network; vwifi
   has no hidden BSS to test any of it. Fix F6, Table 1b.
2. **Two real contract mismatches between nwifi and our miniport, both invisible on vwifi.**
   (a) iwlbe completes `OID_DOT11_DISCONNECT_REQUEST` synchronously and raises the DISASSOCIATION later
   (oid.c:757/884 → mlme.c:1483); nwifi, which blocks on a pending request and expects the indication
   first (as vwifi does), moves to Associating in between, takes the late disassociation as a lost
   link and **refuses the new association** (msm.c:1186). On the device under test, choosing another
   network while connected fails. (b) iwlbe never raises `ROAMING_START/COMPLETION` or `LINK_QUALITY`:
   no roaming is ever reported, and the connected signal quality is stuck at **100 %** (on vwifi too).
   Table 2, O12/I8/I9. Fixes F1/F2.
3. **With the firmware not running, the UI lies by omission.** The adapter is kept visible on purpose
   (iwlbe.c:409); after "NWIFI: interface N MAC … ready" every scan completes "successfully" with an
   empty list (`SCAN_CONFIRM(FAILURE)` is turned into `scan_complete` by the service) and every connect
   ends in `connection_attempt_fail` / `ASSOCIATION_FAILURE`. The user sees "No networks found", never
   "adapter not ready". Fix F9.
4. **All five failing apitests are root-caused, with the log to show it.** `WlanAutoSwitch` ×3: nothing
   scans after a `WlanDisconnect`, the auto-config thread is throttled 30 s from the last auto-connect
   (rpcserver.c:556) and the 60 s scan tick lands later still — the log shows no scan request for the
   27 s the test waits. `WlanReconnectAfterLostRoam` ×2: a vwifi fixture bug (engine.c:875) collapses the
   1 s roam into the connect's millisecond, and the service re-queries the live link state per event
   (nwifi_ioctl.c:486-498), so a `ConnectComplete(success)` is reported as a failure with reason
   0x10001 — a real product bug for any fast-roaming adapter. Table 3. Fixes F3/F4/F5.
5. **Hard boundaries users will hit:** the class driver accepts only infrastructure + OPEN / WPA2-PSK /
   WPA3-SAE (control.c:389-460) while the tray and Settings offer WPA1 and WEP networks that then fail
   with "Can't connect"; iwlbe installs CCMP keys only (TKIP fails); enterprise (802.1X) is missing at
   every layer; radio on/off never reaches the NIC (a service flag only); every network is reported as
   802.11g (msm.c:52); no `netsh wlan`.
6. **Our miniport is 32 of vwifi's 34 OIDs** (confirmed): missing `OID_DOT11_EXTSTA_CAPABILITY` (so
   `WlanGetInterfaceCapability` fails on it) and `OID_DOT11_NIC_SPECIFIC_EXTENSION` (`WlanIhvControl`
   fails); neither miniport answers `SUPPORTED_UNICAST_ALGORITHM_PAIR` or `PRIVACY_EXEMPTION_LIST`;
   iwlbe's `RESET_REQUEST` writes no confirm and its PHY list has the wrong layout. Fix F7.

## Files

| file | content |
|---|---|
| `tables/table-1-feature-checklist.md` | 41 rows in four groups (enumeration/radio/scan/list; connecting; profiles; status/GUI/tools): API → service → class driver → what a miniport must do → where tested → status on vwifi → gap on the device under test, each with file:line. 21 works, 7 partial, 3 broken, 7 missing, 3 untested |
| `tables/table-1b-hidden-network.md` | "add a network manually" layer by layer: tray, Settings, API, service, class driver, vwifi (the test hook needed), our miniport, tests — what exists, what is missing, what a fix needs, the proof |
| `tables/table-2-contract.md` | 21 OIDs and 11 indications nwifi uses with an ExtSTA miniport: what nwifi expects → vwifi → iwlbe → verdict; who does the MLME and where the two disagree; the no-firmware behaviour after "interface ready" |
| `tables/table-3-apitests.md` | the five failures: symptom, root cause, evidence (code + log), fix |
| `fix-list.md` | P0 (F1–F5: correctness on the device under test and the apitests), P1 (F6–F12: features), P2 — each with files, the proof on vwifi, risk |
| `info-needed.md` | the eight decisions/facts the next round needs (N1–N8), each with a default |
| `logs/serial-excerpts.txt` | the two WIFI-2 apitest-boot log windows that evidence Table 3 (GUIDs and MACs redacted) |
| `tools-used/` | the four read-only grep scripts used to pin line numbers, coverage and the excerpts |

## Method

Read every file of the chain end to end at the tip: `dll/win32/wlanapi` (spec, main, profile,
notification), `base/services/wlansvc` (rpcserver, scan, connect, profile, nwifi_ioctl, notify, core,
wlansvc), `drivers/network/nwifi` (control, msm, filter, supplicant), `drivers/network/dd/vwifi`
(engine, oid), `drivers/network/dd/iwlbe` (oid, mlme, iwlbe), the tray flyout (7440-9450), the Settings
network page, the three tools, the apitests (`autoswitch.c`, `recovery.c`, `vwifi.c`, coverage of the
rest). Line numbers were pinned with `tools-used/wifi6-lines.sh`. The two failing tests were traced
through the code and then checked against the WIFI-2 serial log (`logs/serial-excerpts.txt`).

## Open rows (not settled this round)

- Tray quick-settings pane and the Settings adapter-properties page: only their entry points and
  radio/airplane wiring were read (trayflyouts.cpp:7873-7901, page_network.cpp:807); their layout was not.
- `WlanProfileKeyMaterial`/`WlanIfTableChurn`/`WlanScanDetachRace` were used as coverage evidence by
  name and pass count, not read line by line.
- The supplicant's SAE H2E path and vwifi's `auth.c` 4-way fixture were read only far enough to place
  them in the contract; no review of their crypto.
- Nothing was run: the five failures' root causes rest on code reading plus one boot's log; the fixes
  in `fix-list.md` are unproven until the named apitests pass.

## Not done / limits

- No edit, no build, no VM (the round was read-only by instruction; the VM became free mid-round and was
  not needed).
- No Intel code consulted or ported; the firmware-side questions (directed scan, roam) are left as
  INFO_NEEDED N1/N2 rather than guessed.
- No test was written; the proofs named in `fix-list.md` are for the next rounds.
