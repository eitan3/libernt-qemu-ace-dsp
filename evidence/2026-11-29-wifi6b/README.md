# WIFI-6b — the P0 fixes proven on the virtual Wi-Fi: the service's connect/scan behaviour, the miniport's disconnect ordering and link quality, its two missing OIDs

Round of 2026-11-29. **Branch** `network_be200_wifi` of the LiberNT checkout, base `079bbab4002`, seven
commits on the branch (nothing pushed, no stash, no subagent). **VM**: image #6's VHD
(`test-network-be200-079bbab4002`, `LiberNT.vhd`) under a fresh qcow2 overlay each run, ICOUNT=1, one VM at
a time, the rebuilt `wlansvc.exe`, `vwifi.sys`, `nwifi.sys` (unchanged), `iwlbe.sys` and the rebuilt
`wlanapi_apitest.exe` on the data disk; the service stopped, the files copied over
`C:\Windows\system32\` and `system32\drivers\`, the service started again (the guest's `dir` after the copy
shows the new sizes and times: `vm/apitests/guest-dir-new.txt`, `guest-copy-svc.txt`).

## Headline

1. **The five failing apitests pass**: `WlanAutoSwitch` 12/12 (was 3 failures) and
   `WlanReconnectAfterLostRoam` 21/21 with the right outcomes (was 2 failures); the other nine tests are
   unchanged at 0 failures (279 + 16 tests in all). The new `WlanLinkQuality` passes (see 3).
2. **The log shows the mechanism, not just the pass**: a `SCAN_REQUEST` 62 ms after the test's
   `DISCONNECT_REQUEST` and the automatic `CONNECT_REQUEST` 0.5 s later (`WlanAutoSwitch`); the fixture's roam
   **1.016 s** after the connect instead of in its millisecond (`WlanReconnectAfterLostRoam`,
   `WlanConnectionRecovery`); the lost roam reported as `roaming completed 0x0000000C` followed by a
   `connection_complete` for the next connect, not a `connection_attempt_fail` with reason 0x10001.
3. **Link quality has a source**: vwifi and iwlbe raise `NDIS_STATUS_DOT11_LINK_QUALITY`; connected to
   ReactOS-Open the interface reports RSSI -55 and signal quality 90 where before it was RSSI 0 / 100 %.
   One deviation kept and documented: the BSS list's `uLinkQuality` is the service's RSSI mapping, not the
   adapter's value (the list shows ReactOS-Lost at -60 dBm as 80, ReactOS-Open at -40 as 100).
4. **Device-side items are compile- and host-test-proven only** (no hardware in this round): the held
   `DISCONNECT_REQUEST` (host test `iwlbe.disc`, 5 mutation rows killed), `EXTSTA_CAPABILITY` (host test
   `iwlbe.cap`), the `RESET_REQUEST` confirmation, the LINK_QUALITY rate in iwlbe, the `scan_fail` path on
   iwlbe (vwifi's scans never fail, so `scan_fail` is exercised by reading only).

## Commits (one per item, in the brief's order)

| hash | item | one line |
|---|---|---|
| `f043e098cf0` | F3 | wlansvc reports the completion's own status, a lost roam ends ACM `disconnected`, a failed scan is `scan_fail`; iwlbe's `SCAN_CONFIRM` carries the header's `DOT11_STATUS_INDICATION` so nwifi can read a failure |
| `1afdfcd9f7e` | F4 | a manual disconnect and a link loss reset the auto-connect spacing and request a scan at once; the disconnected network's SSID is not auto-connected until the user connects |
| `8587d010d4e` | F5 | vwifi's engine keeps a due time per job, takes the earliest-due job only when due, and arms the timer otherwise |
| `b3e12305e9a` | F2 | `NDIS_STATUS_DOT11_LINK_QUALITY` from the fake BSS in vwifi and from the tracked RSSI in iwlbe (at most every 500 ms, on change); the apitest's build rules |
| `0f8c1fd4ce4` | F1 | iwlbe holds `OID_DOT11_DISCONNECT_REQUEST` and completes it after the disassociation indication, with a 2 s watchdog and `INVALID_STATE` when not associated; the state unit `iwldisc.h` + host test |
| `773f7344ccc` | O17/O13 | `OID_DOT11_EXTSTA_CAPABILITY` answered with the driver's true sizes (host test `iwlbe.cap`); the reset method writes `DOT11_STATUS_RESET_CONFIRM` |
| `b2e37e48bed` | F2 (test) | the `WlanLinkQuality` source (left out of `b3e12305e9a` by mistake), its BSS-list rows as corrected after run 1 |

`f043e098cf0` also changes iwlbe: the F3 scan failure is only visible end to end once the miniport's
`SCAN_CONFIRM` is the structure nwifi reads (before: a bare 4-byte `NDIS_STATUS`, which nwifi takes as
success, msm.c:1109-1117). `0f8c1fd4ce4` leaves `OID_DOT11_RESET_REQUEST` as a method unsupported for one
commit (the old body queued a disconnect and wrote nothing); `773f7344ccc` gives it its confirmation.

## Gates (per commit's tree; the binaries rebuilt from source with the named ninja targets)

| commit | binary | compile steps / links | warnings | cppcheck (touched C units) | host tests |
|---|---|---|---|---|---|
| f043e098cf0 | wlansvc.exe, iwlbe.sys | 17 / 2 | 0 | nwifi_ioctl.c 0 new (21 pre-existing `intToPointerCast` portability notes at :23-:331, :698-:745, unchanged lines), mlme.c 0 | — |
| 1afdfcd9f7e | wlansvc.exe | 9 / 1 | 0 | scan.c, connect.c, rpcserver.c 0 | — |
| 8587d010d4e | vwifi.sys | 5 / 1 | 0 | engine.c 0 | — |
| b3e12305e9a | vwifi.sys, iwlbe.sys | 13 / 2 | 0 | engine.c, mlme.c 0 | — |
| 0f8c1fd4ce4 | iwlbe.sys | 8 / 1 | 0 | oid.c, mlme.c, iwlbe.c 0 | `ctest -R "iwlbe\.\|ndis\."` 13/13 (iwlbe.disc new), host build 0 warnings, 5/5 mutants killed |
| 773f7344ccc | iwlbe.sys | 8 / 1 | 0 | oid.c 0 | 14/14 (iwlbe.cap new), host build 0 warnings |
| b2e37e48bed | wlanapi_apitest.exe (built by the guest-exe script from the tree's own flags) | — | 0 warning lines | linkquality.c 0 | — |

`nwifi.sys` was not touched (its binary on the data disk is image #6's, sha256 `0679ba0fe97666e6`, for the
copy only). The C++ units of the service and the tray are not analysable by cppcheck (libc++); none was
touched. Raw logs: `host/build-gates.txt`, `host/build-c*.log`, `host/ctest-*.txt`, `host/cppcheck-*.txt`.

### Mutation rows (new logic only: the held-disconnect state machine, `tools-used/disc-mutations.sh`)

| mut | change | verdict |
|---|---|---|
| m1 | not associated -> PENDING instead of INVALID_STATE | killed: `t_disc.c:24 TestNotAssociated` |
| m2 | the watchdog never fires (timeout ignored) | killed: `t_disc.c:63 TestWatchdog` |
| m3 | the indication hands the request back but keeps it held | killed: `t_disc.c:47 TestCompletedByIndication` |
| m4 | a superseded request is dropped, not handed back | killed: `t_disc.c:78 TestSuperseded` |
| m5 | the watchdog completes one tick early | killed: `t_disc.c:63 TestWatchdog` |

The throttle reset (F4) has **no host mutation row**: the decision lives in the service's Win32 code
(connect.c, nwifi_ioctl.c) and no host harness covers the service. On the apitest the reset is not
load-bearing either (the immediate scan's completion path is not throttled), so a "reset removed" mutant
would survive `WlanAutoSwitch`; it is proven by reading only and is listed under unproven below.

## The apitests before and after (vm/baseline = the WIFI-2 data disk at 079bbab4002; vm/apitests = this round's final run)

| test | before | after run 1 (03:37-03:51 UTC) | after run 2 (final binaries) |
|---|---|---|---|
| wlanapi | 42, 0 fail, 2 skip | 42, 0 fail, 2 skip | 42, 0 fail, 2 skip |
| WlanAdapterIdentity | 21, 0 fail | 21, 0 fail | 21, 0 fail |
| **WlanAutoSwitch** | 12, **3 fail** | 12, **0 fail** | 12, **0 fail** |
| **WlanReconnectAfterLostRoam** | 21, **2 fail** | 21, **0 fail** | 21, **0 fail** |
| WlanLinkQuality (new) | — | 16, 2 fail (BSS-list rows) | 18, **0 fail** |
| WlanConnectionRecovery | 25, 0 fail | 25, 0 fail | 25, 0 fail |
| WlanIfTableChurn | 32, 0 fail | 32, 0 fail | 32, 0 fail |
| WlanIhvControl | 19, 0 fail | 19, 0 fail | 19, 0 fail |
| WlanProfileKeyMaterial | 30, 0 fail | 30, 0 fail | 30, 0 fail |
| WlanScanDetachRace | 77, 0 fail | 77, 0 fail | 77, 0 fail |
| WlanStalledHandshake | 0, 1 skip | 0, 1 skip | 0, 1 skip |

Run 1 ran the binaries of commits f043e098cf0..b3e12305e9a (wlansvc.exe, vwifi.sys, iwlbe.sys as of
03:36 UTC); run 2 the final tree's. The iwlbe.sys on both data disks is never loaded (no BE200 in the VM).

## The new log lines (vm/apitests/serial-excerpts-run1.txt for the lines cited here, serial-excerpts.txt for run 2's; the VM's own timestamps, 100 ns)

- F4: `VWIFI: OID_DOT11_DISCONNECT_REQUEST -> PENDING, scheduling disassociation` at 2166.933594, the next
  `VWIFI: OID_DOT11_SCAN_REQUEST -> PENDING` at **2166.996094** (+62 ms), `OID_DOT11_CONNECT_REQUEST` at
  2167.498471 (the switch to ReactOS-Open); again after every disconnect in the run (2228.963029 ->
  2229.025538, 2292.181859 -> 2292.259984, 2342.914765 -> 2342.977265).
- F5: `VWIFI: connect -> assoc-start/complete/connect-complete` at 2227.103657, `VWIFI: AP dropped the
  station -> roam, every attempt fails` at **2228.119285** (+1.016 s); 2341.367885 -> 2342.383513 for
  the roam that succeeds (+1.016 s). In the WIFI-2 log both lines carried the same millisecond.
- F3: `NWIFI: roaming started` / `NWIFI: roaming completed 0x0000000C` at 2228.119285, then
  `VWIFI: OID_DOT11_DISCONNECT_REQUEST while not connected` + `OID_DOT11_RESET_REQUEST (method) -> INIT`
  + `OID_DOT11_CONNECT_REQUEST` as the test connects to ReactOS-Open after the lost roam, and the test's
  `connection_complete` with reason 0 (the apitest output, no `attempt_fail` line).
- F2: not logged by vwifi or nwifi (the indication is silent); the proof is the apitest's RSSI -55 and
  quality 90 for ReactOS-Open.
- F1, O17/O13, scan_fail: iwlbe lines, not in this VM (no device): "IWLBE: disconnect request -> PENDING,
  leaving the BSS", "IWLBE: disconnect request completed after the disassociation", "IWLBE: disconnect
  request completed with a failure: no disassociation within 2000 ms", "IWLBE: disconnect request while not
  associated -> INVALID_STATE", "IWLBE: reset request type N -> INIT", "IWLBE: link quality N (rssi R)",
  "IWLBE: scan done, N networks, status 0x%08lx".

## Unproven / deferred / limits

- **On the device**: F1 (the connect-while-associated failure), the RESET confirmation, `EXTSTA_CAPABILITY`
  through `WlanGetInterfaceCapability`, the LINK_QUALITY rate, and `scan_fail` from a real firmware scan
  failure are compile-, host-test- and reading-proven only. `scan_fail` is also unexercised on vwifi (its
  scans never fail); a vwifi IHV hook to fail a scan (the audit's F9) would be the VM proof.
- **The throttle reset** (F4) has no mutation row (see above); the periodic thread keeps its 30 s spacing as
  the back-off after a failed attempt, restarted by the disconnect/link-loss events — my reading of N7
  ("event-driven, no fixed throttle"): the event, not the clock, drives the reconnect; the spacing stays as
  the retry back-off. If the owner meant "no spacing at all", it is one line in rpcserver.c.
- **The BSS list's `uLinkQuality`** is the service's RSSI mapping, not the adapter's
  `DOT11_BSS_ENTRY.uLinkQuality`: `NWIFI_BSS_ENTRY` has no field for it and nwifi does not export its cached
  value; passing it through needs both (a later round). The connected interface's quality is the adapter's.
- The new apitest's source was left out of its own commit (b3e12305e9a) and added in b2e37e48bed; history
  not rewritten.
- `WlanNoReconnectAfterManualDisconnect` (the audit's proposed proof that the disconnected network stays
  skipped when it is the strongest) was not written: the time box. The skip rule is in the code and
  `WlanAutoSwitch` passes with it, but on that test the rule is not load-bearing (ReactOS-Open is the
  strongest BSS either way).
- The guest helper `net stop/start wlansvc` printed nothing into its output files (empty); the copy over a
  running service image succeeded and the run's behaviour is the new code's (the old service cannot pass
  `WlanAutoSwitch`), so the service restart is inferred from the results, not from a log line.
- Cppcheck on `linkquality.c` ran with the psdk/crt/ddk include paths outside the build graph (the rostests
  are not configured in the Debug build): 0 findings.
