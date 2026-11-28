# WIFI-3 — evidence (2026-11-29)

**Image verdict: image #4 (built from `921294b77ca`, which carries both Part R fixes) needs nothing
further from this task before the owner's next test; the three Part H commits on top of it
(`5ae432d68f1`, `3ef8b114016`, `246b3da5912`) are guard and refactor only — no behaviour change on
the device — and can go into the following image.**

Branch `network_be200_wifi`, checkout `/home/megan/Projects/LiberNT` on CachyOS, tip
`246b3da5912`, tree clean. Nothing pushed by this task (`fa46674deae` and `921294b77ca` were
pushed by Megan for image #4). Reference: `refs/net/` of the plan repo (Linux `torvalds/linux`
`f93eb7cfc4bf`), GPL-2.0 OR BSD-3-Clause, definitions re-declared with a citation only.

## Commits (`commits.txt`)

| hash | what |
|---|---|
| `fa46674deae` | [IWLBE] Post the receive buffers before the firmware is started (Part R fix 1) |
| `921294b77ca` | [IWLBE] Keep the paging image in DRAM until the device stops (Part R fix 2) — **image #4 built here** |
| `5ae432d68f1` | [IWLBE] Give the bus its own peripheral read; the callbacks are the bus's alone (Part H step 1) |
| `3ef8b114016` | [HOSTTESTS][IWLBE] Guard the bus glue: the register callbacks are reached only through the bus (Part H step 2, `iwlbe.bus_glue`) |
| `246b3da5912` | [HOSTTESTS][IWLBE] The fake bus checks the context every callback receives (iwlbe.rxhw, 5 tests) |

## Part H — the guard and its proof

`iwlbe.bus_glue` (`submodules/host-tests/iwlbe/bus-glue-test.py`, in the style of
`ndis.miniport_characteristics`): reads `drivers/network/dd/iwlbe/*.c` with the comments blanked; an
assignment `<x>-><field> = <name>;` whose field is one of the seven IWL_BUS callbacks names a
callback; every other occurrence of that identifier in the driver's `.c` files fails the test with
its file:line (a definition is the name opening a line, followed by `(`). `--root` is the tree.

| tree | result | file |
|---|---|---|
| parent of the fix, `832c106a140` (`git archive` of the driver dir under `/tmp/wifi3/parent`) | **FAIL, rc=1**: `trans.c:749` and `trans.c:750` — "IwlBusReadPrph is called or named directly" — the two lines of `IwlRxHwInit`; 6 callbacks ok | `host/bus-glue-on-the-parent.txt` |
| `25a095fc1cb` (Megan's fix, before Part H) | **FAIL, rc=1**: `trans.c:750` and `:751`, the same two calls now with the adapter | `host/bus-glue-on-the-pre-h.txt` |
| tip after `5ae432d68f1` | **PASS, rc=0**: 7 callbacks reached only through the bus, 0 direct uses | `host/bus-glue-on-the-tip.txt` |
| mutant: the read-back of the tip changed to call `IwlBusReadPrphCb(Adapter, …)` directly | **FAIL, rc=1** at `trans.c:772` | `host/bus-glue-mutation.txt` |

Part H step 1 (`5ae432d68f1`): `iwlboot.h` gains `IwlBusReadPrph(PIWL_BUS, unsigned int)` (the plain
twin of the 64-bit inline, passing `Bus->Context`); the driver's static callback is renamed
`IwlBusReadPrphCb` (the only name that collided with an inline; the other six keep theirs) and the two
read-backs go through the bus. `246b3da5912` makes the fake bus of `iwlbe.rxhw` record the context every
callback receives and runs the plain read, the 64-bit read and the whole RX sequence through the bus
asserting the sentinel — the host test that "could not see it" now can.

Build gate on the final tree (`host/build-final.txt`): `ninja iwlbe.sys iwlbe_inf_files` (named
targets, `CCACHE_DISABLE=1`, the driver's units touched to force a full recompile) — 8 compile steps,
1 link, **0 warnings, 0 errors**; `iwlbe.sys` sha256 `57d9995556ac3453…`, 380,928 B. The same gate
was run and green before each of `fa46674deae`, `921294b77ca`, `5ae432d68f1`
(`host/build-rfix1/2/h1.txt`). cppcheck 2.22 (the gate script's define set, `--platform=win64`): 0
findings on `trans.c` after each of the three driver commits and on `t_rxhw.c`
(`host/cppcheck-*.txt`).

`ctest --test-dir /tmp/ht-e1a -R "iwlbe\.|ndis\."` on the final tree (`host/ctest-final.txt`):
**11 of 11 passed** — `ndis.rnr`, `ndis.poll`, `ndis.rtl8125`, `ndis.nvnet_rx_burst`,
`ndis.vmxnet3_rx_burst`, `ndis.e1000_interrupt_rearm`, `ndis.miniport_characteristics`,
`iwlbe.rxhw` (5 tests, `host/iwlbe_rxhw-direct-run.txt`), `iwlbe.ctxt`, `iwlbe.fwparse`,
`iwlbe.bus_glue`. Host units built with the named targets, 0 warnings.

## Part R — the path that runs first on the real BE200

Read: `iwlbe.c` (Initialize order), `trans.c` (all), `ucode.c`, `fwparse.c`, `iwlhw.h`,
`iwlboot.h`, `iwlbe.h`, `rx.c`, the first 200 lines of `mac.c`. The real file walked with the
parsers' own logic (`tools-used/tlvwalk.py`, `caps.py`): 69 sections = 29 LMAC + 19 UMAC + 19 paging
(separators at 29 and 49), no zero-length section, 638,760 / 512,640 / 562,808 bytes; IML 13,944 B;
PNVM 295,636 B with 16 SKU TLVs, the section for `0047:0112` has 2 chunks (29,948 B); capability 32
(`FRAGMENTED_PNVM_IMG`, `capa[1]` bit 0) is set, so the descriptor form the driver uses is the
reference's.

| # | file:line (before the fix) | defect | on the machine | fix | proof |
|---|---|---|---|---|---|
| R1 | `trans.c` `IwlKickFirmware` :779-781 | `IwlResetRx` fills the free ring (RxWrite=504) and `IwlRxHwProgram` resets `FRBDCB_WIDX` to 0, but the write pointer `HBUS_TARG_WRPTR` (`IwlRestockRx`) was written only on the ALIVE cause and after servicing frames: from ROM start to ALIVE the device saw an empty free ring | the firmware delivers ALIVE through the receive queue and needs a free buffer for it: **no ALIVE from firmware after 2 s** (a hang of the bring-up before ALIVE) | `fa46674deae`: `IwlRestockRx(Adapter)` right after `IwlRxHwInit` | reference `pcie/rx.c:1177-1184` `iwl_pcie_rx_init`: `iwl_pcie_rx_mq_hw_init` then `iwl_pcie_rxq_restock` + `iwl_pcie_rxq_inc_wr_ptr`, before `start_fw`; ALIVE restock at `:2009-2015` kept. Encoding `(write & ~7) \| ((0+512) << 16)` = `round_down(write, 8) \| HBUS_TARG_WRPTR_RX_Q(0)` (`iwl-csr.h:559`). Reasoned (NDIS-bound code): the only pre-change call sites were post-ALIVE |
| R2 | `trans.c` `IwlFirmwareAlive` :824 | `IwlFreeFirmwareDram` frees every firmware DRAM entry, and the entries after the LMAC+UMAC image are the paging sections — 19 of them, 562,808 B in this image — which the running firmware reads to page its code in | from ALIVE on, the firmware DMAs its paged code from memory `NdisMFreeSharedMemory` has returned; `IwlLoadPnvmDram` allocates from the same pool right after | `921294b77ca`: `FwDramImageCount` set where the image ends; `IwlFreeLoadedImage` at ALIVE frees the image entries and the IML only; the full free (stop, free rings, re-kick) is unchanged | `pcie/ctxt-info.c:140-150` ("paging memory … can be freed only when the device goes down"), `trans-gen2.c:388-393`, `ctxt-info-v2.c:326-362` (`alive = true` frees IML + `dram->fw`); `iwl_pcie_ctxt_info_free_paging` only in the stop path (`ctxt-info.c:95`). Copy order LMAC, UMAC, paging into consecutive `FwDram` entries |

Reported only (uncertain or not on the boot path; none applied):

| # | where | what | effect | proposed fix |
|---|---|---|---|---|
| R3 | `trans.c:179-230` `IwlGrabNicAccess` / `IwlReleaseNicAccess` / `IwlReadPrph` / `IwlWritePrph` | NIC access and the two-register HBUS peripheral window are not serialized (the reference holds `reg_lock`). On the normal path only one thread uses PRPH, but the worker's `IwlReportError → IwlLogBootState` (PRPH reads) can interleave with the init thread's `IwlLogBootState` or PNVM doorbell write when the firmware errors during boot | on an error: a read of the wrong peripheral (garbage boot-state line) or a doorbell value written to the wrong address | a spin lock around grab/access/release (NDIS spin lock, DISPATCH_LEVEL-safe); a hot-path change, so left for a decision |
| R4 | `trans.c:863-891`, `:1180-1196` `IwlArmNotification` / `IwlWaitNotification` / `IwlDispatchPacket` | after a timed-out wait the worker can still match the old group/command; its `InterlockedExchange(NotifArmed, 0)` then discards the next arm and stores the late payload under the new name | a late PNVM packet after the 1 s timeout disarms the INIT_COMPLETE wait: a spurious "no INIT_COMPLETE" | a generation counter in the arm, compare-exchanged by the worker (and the group/command read under it) |
| R5 | `fwparse.c:88`, `iwlfw.h` `Capabilities[4]` | the file carries capability TLVs for indices 0-4 (`capa[4] = 0x1f`); index 4 is dropped | none today (`Capabilities` is never read); a future reader of capabilities 128+ would see 0 | widen to `[5]` or assert on a dropped index |
| R6 | `iwlhw.h:35-39`, `ucode.c:151` `IwlReadMacAddress` | the four `CSR_MAC_ADDR*` registers (`0x030-0x03C`) are unverified (the header says so); `0x03C` is also `CSR_GIO`, which `IwlApmInit` sets to `L0S_DISABLED`, so the STRAP read yields `{Low>>24…, 0, 2}` — "valid" unless bit 0 of `Low>>24` is set | a wrong permanent MAC (never all-zero, so the OTP read is skipped) goes into `MAC_CONFIG`; no crash; association may fail | verify the address in the next log; the reference takes it from the NVM/OTP data (`iwl_nvm_parse`), not from CSRs — INFO_NEEDED: which OTP/NVM path applies to GL |
| R7 | `ucode.c` `IwlLoadPnvm` | no reduce-power image (`iwl_pnvm_load_reduce_power_to_trans`, `fw_pnvm.c:481`); the scratch's reduce-power fields stay 0 | firmware runs without the reduced-power table (power/regulatory behaviour), no crash | a later feature |
| R8 | `trans.c:1261` `IwlServiceRx` | restock gated on `FirmwareAlive`: a frame serviced before `IwlWaitAlive` sets it (the ALIVE notification itself) returns its buffer to the free ring but the device learns of it only at the next restock | one buffer in limbo until the next frame; no failure | restock unconditionally (the reference does), now that the initial post happens before ROM start |
| R9 | `ucode.c:180` `IwlWaitAlive` | `IwlLe16(NotifData)` read before the `NotifLength` check | none: a zeroed 256-byte array; the status check fails anyway | reorder |

Checked and found right: the ISR/DPC/worker contexts (`MiniportInterruptContext` is the adapter on
every handler; the DPC only signals the worker event); **an early or spurious MSI is harmless**
(Megan's FYI 2): `IwlIsr` returns before touching the device while `IntMask == 0`, which it is until
`IwlStartHardware` sets it after the rings exist, and the worker gates on `Registers &&
DeviceEnabled`, both set after `IwlAllocateRings`; no wait or stall at DISPATCH_LEVEL in the ISR or
DPC (`KeStallExecutionProcessor` only in the init and worker threads); `KickTick`/`Loading`,
`MsiMessages`, `RxFreeBd`/`RxStatus`/`PrphInfo` are set before they are read (`IwlLogBootState`
checks `PrphInfo.Va`; `IwlStopWorker` joins the worker before `IwlFreeRings`); the TLV and PNVM
parsers are bounds-safe on the real file (every length checked against the remaining bytes before
use, section array capped at 194, chunks at 64); the 512-entry ring arithmetic (`RxRead/RxWrite &
511`, 504 posted, ids 1-504 validated, TX in-flight bounded to 32 buffers); the PNVM doorbell rung
with no PNVM matches the reference (`fw_pnvm.c:480-489`); **every `DPRINT` of the driver**
(`tools-used/dprint-scan.py`, `host/dprint-scan.txt`): 73 calls, each conversion's argument type
resolved from the headers, locals, params, casts and known returns — 0 wrong conversions, 0 argument
count mismatches (one expression verified by hand, `mlme.c:551`, and two SDK types cited:
`windot11.h:1259/2029`, `nwifi_sae.h:35-36`).

## What is not verified

- Nothing ran on the device or in a VM (none needed for this task): R1 and R2 are proven against
  the reference's order and lifetime, not by a boot. R1 in particular proves the host's order, not
  the firmware's behaviour without buffers (it may stall or drop; the reference never exercises it).
- The ALIVE notification is assumed at least 120 bytes (SKU id at 108); `IWL_ALIVE_SIZE` 152 is
  defined but unchecked.
- R6 (the MAC address) can only be read off the next real log.
- The boot-structure golden offsets (`iwlbe.ctxt`) were not re-derived; unchanged since WIFI-2.

## Incident

Megan's tree hold for image #4 arrived seconds after a Part H edit to `iwlboot.h` had been written
(the inline; `trans.c` was untouched). `iwlboot.h` was dirty on top of `921294b77ca` from ~23:10:40
to ~23:11:22 and restored to HEAD at once; the intended change was saved as a patch and re-applied
after "tree free". Image #4 was built from a clean tree at `921294b77ca`.

## Inventory

`commits.txt`; `host/` build gates (`build-*.txt`), cppcheck (`cppcheck-*.txt`), ctest
(`ctest-final.txt`, `ctest-ndis-iwlbe.txt`), the guard runs (`bus-glue-*.txt`), the DPRINT scan, the
real-file walks (`tlvwalk-real-file.txt`, `capabilities-real-file.txt`), the direct rxhw run;
`tools-used/` the scripts (`build-gate.sh`, `run-host-tests.sh`, `tlvwalk.py`, `caps.py`,
`dprint-scan.py`; `bus-glue-test.py` is in the tree at `3ef8b114016`). The owner's scrubbed crash
log was read at `/tmp/diag-minipc/netwifi/f419-lastboot.scrubbed.log` (lines 494-520: MSI registered
24.142 s, firmware version 24.189 s, hardware started 24.251 s, page fault 24.283 s, `RCX
0x03a09820` = `RFH_RXF_DMA_CFG` as a peripheral address) and not copied anywhere.
