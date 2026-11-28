# WIFI-2 — the network drivers on real hardware, Phase 2: the fixes, their host tests and the VM rows (evidence/2026-11-28-wifi2)

Round of 2026-11-28. **Branch** `network_be200_wifi` of LiberNT, from the tip `f92638bbfeb` (the
network test image `test-network-be200-cb5a06cdaec`) to `832c106a140`, eight commits (`host/commits.txt`):
rtl8125 registers with the revision 2 header, usbasix too (the new host test found it), the iwlbe
boot diagnostics, the receive engine programmed before the firmware starts, the MSI request, the
golden host tests for the boot structures and the firmware parsers, and the rule 7 citations.
**Images**: the network image (its VHD, `vm/network-image-PROVENANCE.txt`) under a fresh overlay for
the two boots of this branch's drivers, and the audio image `test-audio-p5final-486b024c9b1`
(`vm/baseline-image-PROVENANCE.txt`) for the attribution boot; none of the new drivers is in either
image, they were carried in on the data disk. Every VM: `ICOUNT=1`, one at a time, q35 TCG `-smp 1`
(`tools-used/vmcommon.sh`, re-pointed from the E5-fix round), nothing compiled meanwhile. **Nothing
here was driven on real hardware**: the BE200 and the Realtek exist only on real hardware.

## The headline

- **rtl8125 registers.** A root-enumerated pseudo device with a test-only INF bound to the rtl8125
  service (`tools-used/overlay/netrtl8125t.inf`, overlay only) loads the new `rtl8125.sys` in a VM
  with no Realtek hardware: `RTL8125: registered with NDIS 6.20, characteristics header revision 2`
  (`init.c:630`), then `RTL8125: initialization failed 0xc0010006` (`init.c:455`) —
  NDIS_STATUS_ADAPTER_NOT_FOUND at the hardware access, the expected end of a device with none
  (`vm/rows/driver.log`, `vm/rows/serial.log`, `vm/pouch-files/rows-rtl8125.txt`). The old driver
  printed `NdisMRegisterMiniportDriver failed 0xc0010005` four times on real hardware; that
  number is NDIS_STATUS_BAD_CHARACTERISTICS (`ndis.h:949`), not STATUS_ACCESS_VIOLATION.
- **iwlbe's new DriverEntry and Initialize run**: the same with `netiwlbet.inf`: `device node
  registered: ROOT\NET\0001`, then `IWLBE: initialization failed 0xc000009a` (`iwlbe.c:447`) —
  STATUS_INSUFFICIENT_RESOURCES, the root device has no resources to map. The firmware path is not
  exercised in a VM; the next boot on real hardware is its test.
- **The vwifi regression is not a regression.** On the pristine network image (none of this branch's
  drivers loaded) the ten wlanapi apitests run 279 tests with 5 failures: `WlanAutoSwitch` 3
  (`autoswitch.c:126/130/131`, no automatic switch to the stronger fake AP) and
  `WlanReconnectAfterLostRoam` 2 (`recovery.c:349/351`, "ReactOS-Lost did not connect"). The same two
  tests on the audio image (`vm/baseline/`) fail with the same five lines: the five are the
  vwifi engine's, pre-existing on master, untouched by this branch. 3 skips: `wlanapi`'s two
  "No wireless interface is available" (vwifi is installed by the next test) and the stalled
  handshake case (waits for the 10 s key start timeout). `NWIFI: DriverEntry succeeded` at 8.09 s
  and `VWIFI: DriverEntry` / `MiniportInitializeEx (virtual radio)` at 1084 s in the apitest boot.
- **Host gates**: `iwlbe.sys`, `rtl8125.sys`, `usbasix.sys` rebuilt from their sources with
  `ninja iwlbe.sys rtl8125.sys usbasix.sys` — 15 compile steps, **0 warnings, 0 errors**
  (`host/build-gate-0-warnings.log`). cppcheck live (the probe finds the injected read,
  `host/cppcheck-probe.txt`) and **0 findings** on the eight touched C units: the five driver units
  from the build's compile database (`host/cppcheck-kernel-units.txt`), the three host tests from the
  scratch build's (first run 7 `assertWithSideEffect` in `t_fwparse.c`, fixed in `3363bcc10ed`, 0
  after: `host/cppcheck-host-units-first-run.txt`, `host/cppcheck-host-fwparse-after.txt`). The ten
  NDIS and iwlbe host tests pass (`host/ctest-ndis-iwlbe.txt`); the four "Not Run" of the whole
  scratch suite are the audio round's tests whose executables were never built here
  (`host/ctest-all-summary.txt`).
- **The new characteristics test fails on the parent of the fix**: 20 of 22 miniports pass,
  rtl8125 and `usb/usbasix` named (`host/miniport-characteristics-on-the-parent.txt`); 22 of 22 on
  the tip (`host/miniport-characteristics-on-the-tip.txt`).
- **Mutations**: the receive engine sequence 9 killed / 0 survivors, the boot structures 8 / 0, the
  image and PNVM parsers 11 / 0 (`host/mutation-iwlbe-{rxhw,ctxt,fwparse}.txt`); every mutant
  died at an assertion except three that no longer compiled (an unused parameter), counted as killed.

## The block

| block | the VM / overlay | what it ran | result |
|---|---|---|---|
| the registration rows | `disk/wifi2-firstboot.qcow2` (fresh over the network VHD), data disk `rows.img` with the two new `.sys`, the two test INFs, `rootdev.exe`, `wlanapi_apitest.exe` | `tools-used/wifi2-rows.sh`: the first-boot installer cancelled, the console, `dir D:\`, `rootdev ROOT\RTL8125TST`, `rootdev ROOT\IWLBETST` (its last step, the apitest without a test name, printed the usage: see the attempts) | **PASS** both rows (rc 0, wall 899 s, of which 600 s the mis-typed apitest wait) |
| the vwifi row | a fresh overlay over the same VHD, fresh data disk `apitests.img`, no test node | `tools-used/wifi2-apitests.sh`: the ten apitests by name, each capped at 300 s | **PASS as a regression**: 279 tests, 5 failures all pre-existing (rc 0, wall 628 s) |
| the attribution | `disk/wifi2-baseline.qcow2` (fresh over the audio image's VHD), data disk `baseline.img` | `tools-used/wifi2-baseline.sh`: `WlanAutoSwitch`, `WlanReconnectAfterLostRoam` | the same 5 failures, the same lines (rc 0, wall 230 s) |

The data disk got a different letter on each boot (D:, then E:, then F:, then D: on the audio image):
the scripts take the letter `pouchfind` reports; the registration boot typed the literal `D:`.

## The attempts that did not reach their rows (`attempts/`)

- `rows-attempt1`: the first boot of the network image opens "LiberNT Setup" on its **language page**;
  the audio round's wizard chords (storage page, account page, component page) landed on the wrong
  page and the Run dialog never opened (`02-console.png`). The installer is now cancelled with
  Escape and a confirming Enter.
- `rows-attempt2`: my `alive` check typed `%POUCHDRV%` before `pouchfind` had set it. The console was
  open (`02-console.png`); the check was dropped.
- `rows-attempt3`: with the launch typed as `%POUCHDRV%\rootdev.exe ...` the guest answered "The
  system cannot find the path specified" although the redirect to `%POUCHDRV%:\` worked and
  `drive.txt` read `D`; with the literal `D:\rootdev.exe` the same command ran. Not investigated
  further: the rows type the literal letter.
- `apitests-attempt1`: the first apitest boot ran `wlanapi` to its end ("42 tests executed (0 marked
  as todo, 0 failures)", on `apitests-attempt1.img`), but the summary grep copied from the audio
  round ("Tests executed:") did not match the harness's "N tests executed", so the loop ran into its
  cap and the boot was stopped; the pattern was corrected.
- `apitests-attempt2`: the pouch got E: and the script had D: hard-coded; the letter is now taken
  from `pouchfind`.

## Not done / limits

- No BE200 and no Realtek in the VM: the firmware bring-up, the SecBoot state, the receive engine's
  read-back and the negotiated interrupt mode on the device are for the next boot on real hardware; the log
  lines to look for are in the Phase 2 report.
- `IWL_CMD_RX_MPDU`, `IWL_CMD_STA_REMOVE`, the command structure offsets, the ALIVE response layout,
  the TLV start offset, the PNVM skip marker and the PHY chain positions are still uncited; the
  `CSR_MAC_ADDR_*` names have no source in iwl-csr.h.
- The first-boot installer's language page, the `%POUCHDRV%` launch failure and the harness's summary
  wording cost three boots; they are recorded so the next round does not pay for them.
