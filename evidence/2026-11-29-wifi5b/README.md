# WIFI-5b: the audit's proven items for image #6

Branch `network_be200_wifi`, base `4592bdfe08e`, seven commits (one per item), tree clean at
the tip, nothing pushed. No VM round: the device lines below are what the code prints, not
observed output. Evidence: `logs/` (build, cppcheck, ctest), `tools-used/` (the gate scripts).

## Commits

| # | Commit | Item | Change |
|---|--------|------|--------|
| 1 | `5a705c258d2` | Interrupt mode declared | INF `[iwl.Interrupt.Reg]` gains `HKR, , AllowMSIX, 0x00010001, 0` (REG_DWORD at the hardware key root, where `PciPdoApplyLegacyInterruptPolicyFromKey` reads it). No bus code change. |
| 2 | `5cb963d4228` | Interrupt log line | `IwlPciInterruptCaps` (the capability walk) + `IwlPciInterruptMode` (name from the enable bits); called once at registration and reused by `IwlLogBootEnd`. |
| 3 | `a530aecf279` | ISR/DPC counters | `IsrEntries`/`DpcEntries` (interlocked) in the adapter; `IwlIsr`/`IwlDpc` count every entry; printed by `IwlLogBootSample`. |
| 4 | `6dc3d6a716e` | Nothing between context build and ROM_START | `IwlLogPrphEcho` call removed from `IwlKickFirmware`; now read inside `IwlLogBootEnd` after the program-counter line. Format kept. |
| 5 | `b18943a1fbe` | WFPM at a failed boot | Five definitions in `iwlhw.h` with citations; one line in `IwlLogBootEnd`, raw values. |
| 6 | `70d40c2b091` | Parent bridge command | `PdoStartDevice`: read-only `PciHalReadConfig` of the parent bridge's command register, one line per bridged device. |
| 7 | `b0090984fb2` | Boot-path waits | `IwlPrepareCardHw` inner loop: 150000 us budget in 200 us `KeStallExecutionProcessor` steps (750 polls), the reference's bound; ms sleeps stay on the thread path. |

### Item 1 proof (the bus takes the MSI branch)

`drivers/bus/pci/pdo.c`, on every key `PciPdoDetermineInterruptPolicy` opens (:1103 enum key,
:1117 device key) the standard policy is applied and then the legacy override, on the same handle
(:1112-1113, :1122-1123): so `AllowMSIX = 0` clears `UseMsix` after `MSISupported = 1` set it,
on the second key too; nothing after :1160 re-applies the standard policy. `:574
*AllowMsix = (*(PULONG)ValueInfo->Data) != 0;` makes the zero stick. `PdoStartDevice`:
`:5667 PciPdoDetermineInterruptPolicy(..., &MsiAllowed, &MsixAllowed, NULL)`; `:5702 if (MsixAllowed
&& MsixCapability)` is not taken; `:5738 PciPdoEnableMsi` is; `:5743 UsingMsi = TRUE`.

### Item 7 proof (reference pcie/trans.c against the driver)

- after the link power-down bit: `usleep_range(1000, 2000)` (:560), a thread sleep -> `IwlSleep(1)`, kept.
- inner loop: `usleep_range(200, 1000); t += 200; while (t < 150000)` (:588-590), 750 polls ->
  `for (Waited = 0; Waited < 150000; Waited += 200)` with `KeStallExecutionProcessor(200)`.
- outer: 10 attempts, `msleep(25)` (:591) -> `IwlSleep(25)`, kept.
- ready-bit poll: `HW_READY_TIMEOUT = 50` us (:533) in `IWL_POLL_INTERVAL = 10` us steps (:2706-2717)
  -> `IwlSetHwReady`/`IwlPoll`, already a stall, unchanged.
- software reset: `usleep_range(10000, 20000)` for BZ (:83-84), a thread sleep -> `IwlSleep(15)`, kept.
- MAC access: `udelay(2)` (:2382) then `iwl_trans_poll_bits_mask(..., 15000)` (:2405) ->
  `IwlGrabNicAccess` (`KeStallExecutionProcessor(2)`, `IwlPoll` 15000), already a stall, unchanged.
- APM clock: `iwl_pcie_activate_nic` `udelay(2)` (:4366), `iwl_trans_poll_bits(..., 25000)` (:4373)
  -> `IwlApmInit` (`IwlPoll` 25000), already a stall, unchanged.

Worst case kept as the reference's: the inner loop can stall up to 150 ms per attempt, 1.5 s over
ten attempts (it used to sleep 150 ticks per attempt).

## Gates (per commit, repeated on the final tip)

| Commit | Build (forced recompile) | cppcheck (touched unit) | ctest -R "iwlbe\.|ndis\." | INF |
|--------|--------------------------|-------------------------|---------------------------|-----|
| 1 | no C unit | - | - | staged file re-read with `git show :.../netiwlbe.inf`: section carries the line, LF kept |
| 2 | iwlbe.sys, 8 steps, 0 warnings | trans.c 0 | 11/11 | - |
| 3 | iwlbe.sys, 8 steps, 0 warnings | trans.c 0 | 11/11 | - |
| 4 | iwlbe.sys, 8 steps, 0 warnings | trans.c 0 | 11/11 | - |
| 5 | iwlbe.sys, 8 steps, 0 warnings | trans.c 0 | 11/11 | - |
| 6 | pci.sys, 8 steps, 0 warnings | pdo.c 0 | 11/11 | - |
| 7 | iwlbe.sys, 8 steps, 0 warnings | trans.c 0 | 11/11 | - |
| final tip `b0090984fb2` | iwlbe.sys + pci.sys, 16 steps, 2 links, 0 warnings | trans.c 0, pdo.c 0 | 11/11 | - |

Build gate: named ninja targets with every `.c` of the touched directories recompiled
(`CCACHE_DISABLE=1`); `iwlbe.sys` 405504 bytes, `pci.sys` 266240 bytes at the final tip. cppcheck
through the build's compile database with the gate script's define set (the headers `iwlbe.h`,
`iwlhw.h` are covered through the units that include them; the gate takes compile units).

## New log lines (exact formats)

At registration (item 2), MODE one of `MSI enabled`, `MSI-X enabled`, `line based`; N = NDIS's
message count, 0 for the line:

    IWLBE: interrupt registered: %s, %lu message(s)

Each boot sample (item 3), two fields appended to the existing line:

    IWLBE: boot %lu ms: int 0x%08lx seen 0x%08lx hw 0x%08lx gp1 0x%08lx iml %lu cr_tail %lu stage 0x%08lx ipc 0x%08lx sleep 0x%08lx isr %lu dpc %lu

At the end of an unsuccessful wait, in this order (items 4 and 5; the echo line is unchanged,
moved):

    IWLBE: boot end pc:<name>=0x<value> ...
    IWLBE: prph echo: chick 0x%08lx rfh 0x%08lx ltr 0x%08lx hwcauses 0x%08lx gp 0x%08lx
    IWLBE: wfpm: arc1 0x%08lx arc2 0x%08lx mac-otp 0x%08lx unknown-otp 0x%08lx d2l 0x%08lx
    IWLBE: boot end rx: stts 0x%04x used ...
    IWLBE: pci int: msi cap 0x%02x ctl 0x%04x msix cap 0x%02x ctl 0x%04x (msi ena %u, msix ena %u, mask %u)

The wfpm fields in address order: `arc1` = WFPM_ARC1_PD_NOTIFICATION 0xA03044 (+UMAC offset),
`arc2` = WFPM_LMAC2_PD_NOTIFICATION 0xA033CC (+UMAC), `mac-otp` = WFPM_LMAC1_PD_NOTIFICATION
0xA0338C (+UMAC), `unknown-otp` = SB_MODIFY_CFG_FLAG 0xA03088 (+UMAC), `d2l` =
CNVI_SCU_SEQ_DATA_DW9 0xA27488 (no offset). The value 0xA5A5A5A5 means the NIC-access grab failed.

PCI bus, per bridged device at start (item 6), both BDFs `segment:bus:device.function`:

    PCI PDO: %u:%02x:%02x.%u parent %u:%02x:%02x.%u command 0x%04x bus-master %s      (%s = enabled | disabled)

Expected on the device next round, from the code: `IWLBE: interrupt registered: MSI enabled, 1
message(s)`; `IWLBE: pci int: ... (msi ena 1, msix ena 0, mask 0)`; `isr N dpc M` rising on a
boot whose interrupts arrive.

## Not done / could not prove

- INFO_NEEDED, wfpm labels: `arc2`, `mac-otp`, `d2l` are the requested output names; the tree's
  names for those addresses are WFPM_LMAC2_PD_NOTIFICATION, WFPM_LMAC1_PD_NOTIFICATION,
  CNVI_SCU_SEQ_DATA_DW9, and the reference prints SB_MODIFY_CFG_FLAG as `WFPM_AUTH_KEY_0`
  (mvm/fw.c:338). No `ARC2`, `mac-otp` or `d2l` register exists in the reference. Relabel if the
  morning tooling does not key on these tokens.
- INFO_NEEDED, wfpm bits: the tree defines only `WFPM_LMAC2_PD_RE_READ` (bit 31, iwl-prph.h:542)
  and `SB_CFG_RESIDES_IN_ROM` (0x80, iwl-prph.h:400); the line prints raw values, nothing decoded.
- The parent bridge's command register is only logged, not changed (as instructed); whether
  bus mastering on the bridge is the cause stays open until the line is seen on the device.
- The `IwlSleep(1)` after the link power-down bit stays a thread sleep (one tick, so >= 1 ms):
  the reference's `usleep_range(1000, 2000)` is a sleep with a 1 ms minimum, not a udelay.
  The reference's `udelay(200)` after the APM clock poll (pcie/trans.c:4382) is not in the tree
  and was not added (not asked).
- `iwlbe.sys` hashes differ between two builds of identical source (link timestamp in the PE
  header); sizes are equal. Not investigated further.
- The content search tool fails on this host's shell; greps ran through `bash -c` scripts.
- No device or VM run in this round: the expected lines are derived from the code paths.
