# WIFI-5 Part B — what the OS gives a bus-master miniport (2026-11-29)

Tree at `4592bdfe08e`, read-only. Columns: what our OS does (file:line, the code not the
comments); the Windows/NDIS contract or the Linux equivalent; verdict **OK / deviation / risk**;
and whether it could explain (a) a firmware error before ALIVE, (b) no frames after ALIVE,
(c) later instability. Ours: `drivers/network/dd/iwlbe/` (trans.c, iwlbe.c, netiwlbe.inf); OS:
`drivers/bus/pci/` (pdo.c, config.c), `drivers/network/ndis/ndis/` (60io.c, 60adapter.c,
60idle.c), `hal/halx86/` (generic/dma.c, apic/msivec.c, apic/apic.c, apic/tsc.c,
apic/rtctimer.c), `ntos/` (io/iomgr/iointr.c, io/pnpmgr/pnpresource.c, mm/nt/ntio.c,
mm/arch/amd64/pte.c, ke/clockint.c, ke/waitobj.c), `sdk/include/ddk/ioaccess.h`.
Cross-check: the emulator boot of image #5 with two e1000e adapters (read, not copied).

## B1 PCI configuration space

| who | what | when | could it hit a starting miniport? |
|---|---|---|---|
| the miniport (trans.c:103-110) | reads COMMAND and adds MEMORY + BUS_MASTER only if missing | InitializeEx | redundant: the bus has already set them (next row) |
| `PdoStartDevice` (pdo.c:5885-5941) | COMMAND = BUS_MASTER (5900-5907: set when EnableBusMaster, or the cached bit, or MSI/MSI-X is used) + MEMORY (5909-5915) + INTX_DISABLE (5925-5929), OR the cached command, written once (5938-5941) | IRP_MN_START_DEVICE, before the miniport's InitializeEx | this is what enables the decodes |
| `PciPdoEnableMsix` (pdo.c:1697-1708) | sets MEMORY decode if cleared, to reach the MSI-X table BAR | inside START_DEVICE | part of the start |
| `PciPdoDisableDecodes` (pdo.c:6011-6034): "DisabledCommand" = COMMAND & ~(IO\|MEM\|BUS_MASTER) | IRP_MN_STOP_DEVICE and SURPRISE_REMOVAL (6289-6296), IRP_MN_REMOVE_DEVICE (6298-6305), both after `Started = FALSE` | **no** on the normal path: the PnP manager sends STOP/REMOVE to the PDO after the function stack (NDIS → miniport) has handled it (Halt); only a surprise removal racing InitializeEx could run it concurrently |
| `PciDecodeEnable` (config.c:216-244) | IO + MEMORY bits only | D0 restore (pdo.c:6971), resume (7077) | no (sleep/resume only) |
| `PciSaveDeviceConfig` / `PciRestoreDeviceConfig` | whole config saved and written back | Dx and system-sleep transitions (7049-7050, 7084-7085), FLR (4786, 4831) | no |
| `PciPdoFunctionLevelReset` (pdo.c:4757-4834): the LinkControl writes at 4764-4829 | reads LNKCTL (and DEVCTL2/LNKCTL2 for v2 caps), saves config and MSI state, waits for TransactionsPending clear, initiates FLR (DEVCTL bit 15), waits, writes back the **saved** values | only when a driver requests a function-level reset through `PciDeviceReset` (4838) | **nothing changes**: it is an identity restore of the firmware's ASPM/link-speed bits; nothing on the iwlbe/NDIS path requests an FLR |

D3 at pdo.c:6113-6118 is `PdoPowerDownForRemove`, called from IRP_MN_REMOVE_DEVICE only (6305).
Device Dx IRPs (7044-7056) save the config and MSI state, write PMCSR and call the platform
power-down; they reach a running adapter only on a system sleep or an explicit set-power.

**ASPM and link speed: the OS never programs LNKCTL of any device.** The firmware's value
stays. The reference behaves the same on Linux for this family: `pci_disable_link_state` runs only
when `!pcie_l1_allowed` and BZ allows L1 (cfg/bz.c:26); `iwl_pcie_apm_config` only reads LNKCTL
(trans.c:216-220). Verdict: **OK** for all of B1; explains none of (a)(b)(c).

## B2 Interrupts

| question | answer (file:line) |
|---|---|
| which capability does the bus enable for an MSI-asking miniport | **MSI-X with one entry** when the function has an MSI-X capability — decided at START_DEVICE, before the miniport runs, regardless of what the miniport will ask. The INF writes `MSISupported=1`, `MessageNumberLimit=1` (netiwlbe.inf:43-47) → `AllowMsi = AllowMsix = TRUE` (pdo.c:614-629); the requirement list asks for the MSI-X form, one descriptor per message, flags LATCHED\|MESSAGE (pdo.c:3466-3475). `PdoStartDevice`: `if (MsixAllowed && MsixCapability)` collects the messages (5702-5732) and calls `PciPdoEnableMsix(MessageCount)` (5831-5842: mask all 1710, map the table 1720, entry 0 = address 0xFEE00000\|dest<<12, data = vector 1746-1760, enable 1823-1828). The MSI capability is left disabled (`PciPdoClearConfigBit(MSI_FLAGS_ENABLE)`, 5877-5878). INTx is disabled (5925-5929). The device log's "calling PciPdoEnableMsix MessageCount=1" is this path. The MSI capability is used only when MSI-X is refused by policy (`AllowMSIX=0`) or absent (5734-5755, `PciPdoEnableMsi` 1404-1560) |
| what `NdisMRegisterInterruptEx` does | `IoConnectInterruptEx(CONNECT_MESSAGE_BASED)` on the PDO (60io.c:1172-1186). The kernel counts the raw message descriptors (iointr.c:258-291), asks the HAL for each vector's route (`HalpGetMessageRoutingInfo`, msivec.c:160-235: a vector in the MSI range, IRQL from its TPR class, the LAPIC destination, data = vector) and connects one KINTERRUPT per message in **Latched** mode (the descriptors carry CM_RESOURCE_INTERRUPT_LATCHED, iointr.c:312-313) (iointr.c:293-354). It writes nothing to the device; the miniport's `MsiSupported` only selects this path (60io.c:1169-1170) |
| the interrupt mask register | MSI mode (UREG_CHICK bit 24): causes in CSR_INT 0x008, mask CSR_INT_MASK 0x00C (ours trans.c:216-233; reference internal.h:963-971). MSI-X mode (bit 25): causes in CSR_MSIX_HW_INT_CAUSES_AD 0x2808 / CSR_MSIX_FH_INT_CAUSES_AD, masks CSR_MSIX_HW/FH_INT_MASK_AD with inverted sense, and an IVAR entry per cause (reference internal.h:972-1008, trans.c:1137-1166) |
| is a one-message interrupt delivered on this kernel | the HAL path is the same for MSI and MSI-X: one address/data pair, a vector with no IO-APIC entry (`HalEnableSystemInterrupt` returns TRUE without programming, apic.c:1243-1248), delivery straight to the local APIC. Not swallowed: an interrupt raised while the CPU is already at or above its IRQL is re-requested with a self-IPI and handled later (apic.c:1364-1404); EOI is unconditional (1421-1430). Cross-check: image #5 in the emulator, two e1000e adapters: `PciPdoEnableMsix MessageCount=5`, vectors 176/160/144/128/112 (data 0xb0..0x70), both adapters link up at 1 Gb/s with receive DMA into the driver's buffers and transmit descriptors read. That proves the table is programmed and messages reach the driver for a device whose mode matches its IVAR; it is **not** a proof for a device told MSI mode while its MSI-X capability is enabled |
| can the OS mask the capability afterwards | `PciSaveMsiState`/`PciRestoreMsiState` around Dx, system sleep and FLR (pdo.c:7049-7050, 7084-7085, 6956-6974, 4787, 4832); `PciPdoFreeMsixConfig`, `PciPdoReleaseMessageRoutes`, `PciPdoClearConfigBit` on stop/remove (6293-6303); the entries past the last message stay masked (1636). Nothing on the running path |

**Verdict: deviation.** The bus puts the function in MSI-X mode (capability enabled, entry 0
programmed, INTx disabled) and the driver tells the device MSI mode (UREG_CHICK bit 24,
trans.c:301) with the causes read from CSR_INT. The reference never mixes the two: with MSI-X it
sets bit 25 and maps every cause to a vector (trans.c:1137-1166); with one vector it uses MSI.
Explains: **(b)** plausibly — if the device's MSI-mode request is driven onto the INTx path the
bus has disabled, no message ever leaves the function and every cause is serviced by the worker's
10 ms poll (trans.c:1895-1901); the device's behaviour in this mixed state is INFO_NEEDED.
**(a) no**: ALIVE would be seen by the poll anyway, and image #4's causes at 46 ms and 203 ms are
consistent with polling (the log cannot tell whether any interrupt was ever delivered — there is
no ISR counter). **(c)** yes if the poll is the only path: 10-15 ms latency per interrupt, lost
RX causes at high rate.

## B3 DMA memory

| question | answer (file:line) |
|---|---|
| the adapter's address limits | the SG description declares `NDIS_SG_DMA_64_BIT_ADDRESS`, MaximumPhysicalMapping 64 KiB (trans.c:46-58) → NDIS builds the DEVICE_DESCRIPTION Master + ScatterGather + Dma32BitAddresses + Dma64BitAddresses, PCIBus, MaximumLength 64 KiB (60io.c:183-197) → `IoGetDmaAdapter`. `HalpGetAdapterMaximumPhysicalAddress`: a master with Dma64BitAddresses gets 0xFFFFFFFFFFFFFFFF (dma.c:475-481); `HalAllocateCommonBuffer` adds a 4 GB boundary (1258-1261), so no buffer crosses 4 GB (the reference's own rule for image blocks, ctxt-info.c:13-47). The reference on Linux uses a 64-bit mask (trans.c:3878-3887): same limits |
| alignment of `MmAllocateContiguousMemorySpecifyCache` | page-granular contiguous frames (`MmAllocateContiguousMemorySpecifyCacheNode` → `MmAllocateContiguousNodeMemory` → `MiAllocateContiguousMemory`, ntio.c:112-192): every common buffer is 4 KiB aligned, even the 48-byte section (the `fw sec:` `base-align` should read 0x1000) |
| is `MmGetPhysicalAddress` the address the device sees | `MmGetPhysicalAddress` returns the CPU page-table translation (ntio.c:257-266) and `HalAllocateCommonBuffer` hands it out as the logical address unchanged (dma.c:1275); no bus translation, no `HalTranslateBusAddress` on the path; the BAR is mapped at its resource address (60io.c:803). **Identity, provided no IOMMU translates.** There is no IOMMU/VT-d code in ntos or hal (only "DMA domains are not implemented", dma.c:2249, 2321): the kernel neither parses a DMAR nor programs a remapping unit. If the firmware left VT-d enabled (Kernel DMA Protection, forced DMA remapping), device DMA goes through the firmware's stale tables or is blocked and nothing here would notice. INFO_NEEDED: whether VT-d is enabled on the device under test (Linux on the same box prints "DMAR: IOMMU enabled" and the DMA addresses differ from the physical ones) |
| cache type of a non-cached buffer | `MmNonCached` → PAGE_READWRITE\|PAGE_NOCACHE (ntio.c:169-174) → `MiCacheNone` (120-122) → PTE **PCD\|PWT** (pte.c:45-46). Neither the kernel nor the HAL programs the PAT (no MSR 0x277 write anywhere; only MTRR save/restore for sleep, hal/halx86/acpi/sleep.c): the firmware's table stays, whose architectural entry 3 (PCD=1,PWT=1) is strong uncacheable. So the `cache` letters of the `fw sec:` line should be `n` on every block, and the memory is UC. `MmCached` is plain WB. The reference's `dma_alloc_coherent` is WB on x86 Linux (the device snoops there); UC is safe for either a snooping or a No-Snoop device. The e1000e run shows only that a QEMU device works with UC buffers (QEMU has no cache model: no evidence for the real device) |
| verdict | **OK** (identity mapping, page alignment, UC as asked, 4 GB rule); one **risk**: an enabled IOMMU would explain (a) and (b) entirely — and would also have broken the ROM's IML load |

## B4 Scatter-gather DMA

`NdisMRegisterScatterGatherDma` (60io.c:242-300) records the description and creates the adapter;
the per-packet calls (`NdisMAllocateNetBufferSGList` → `HalGetScatterGatherList`/`HalBuildScatterGatherList`,
dma.c:118, 1663) would map the NET_BUFFER's MDL pages directly (the SG elements are the MDL pages'
physical addresses; map registers only where the adapter needs bounce buffers) with no copy.
**Our driver never calls them**: every frame is copied into the queue's non-cached `Buffers`
common buffer and the TFD points into that buffer (trans.c:1336-1361). The registration exists
only so the adapter object exists for the common buffers (trans.c:124-128). Cache maintenance:
none needed (UC). Verdict: **OK**; cost is one memcpy per frame (performance only). Explains none
of (a)(b)(c).

## B5 Timing

| wait | implementation | accuracy |
|---|---|---|
| `IwlSleep(ms)` (iwlbe.c:36-44) | `KeDelayExecutionThread(KernelMode, FALSE, −ms·10000)` at PASSIVE_LEVEL: a relative timer wait (waitobj.c:599-650) | rounded **up to a clock tick**; the clock runs at the longest period, 64 Hz = 15.6 ms, unless something asked for finer (clockint.c:399-411; rtctimer.c:23-26, 227). `IwlSleep(1)` ≈ 15.6 ms, `IwlSleep(15)` 15-31 ms, `IwlSleep(25)` 25-40 ms. Cannot return early: non-alertable, and a kernel APC only retries the wait (634-638) |
| `IwlPoll` (trans.c:159-176): APM-init 25 ms poll, grab-access 15 ms poll, set-ready 50 µs | `KeStallExecutionProcessor(10)` per iteration: a TSC busy loop with the boot-calibrated scale factor (tsc.c:305-319), legal at PASSIVE and DISPATCH level | at least the requested time when the TSC is invariant and calibrated; each MMIO read adds ~1 µs. Cannot return early |
| `IwlWaitNotificationEx` (trans.c:1092-1109) | `KeWaitForSingleObject` with relative slices (300/1000/2000/3000/4000 ms, then to 5 s; ucode.c:161-193) | the sample lines can come up to one tick late; the total is bounded by the slices |
| the worker's poll (trans.c:1872) | 10 ms wait | one tick (15.6 ms) |

Verdict: **OK** for correctness, **deviation in granularity**: the reference's 1 ms sleeps are
1 ms (usleep_range), ours are a tick. Explains none of (a)(b)(c) on the ready-at-once path; if the
card is not ready at once, `IwlPrepareCardHw` takes ~2.3 s per attempt instead of 150 ms (up to
~25 s instead of ~1.75 s) and the START IRP is held that long.

## B6 Ordering

`READ_REGISTER_ULONG`/`WRITE_REGISTER_ULONG` are plain `*(volatile ULONG *)` accesses
(sdk/include/ddk/ioaccess.h:31-36): no fence of their own, but volatile accesses are kept in
program order among themselves by every compiler, and x86-64 forwards stores in order. The driver
puts `KeMemoryBarrier()` (a full fence and compiler barrier) before every hand-off of memory to
the device: before the receive write pointer (trans.c:538), before the load interrupt is enabled
(1002), before ROM_START (1021), before the PNVM doorbell (1068), before the TX write pointer
(1368). Between the context build and ROM_START the only operations are the two diagnostic
peripheral reads (C28), the barrier, and volatile MMIO writes; nothing can be omitted (a volatile
store cannot be dropped) or reordered. The reference's `writel` on x86 is the same plain store.
Verdict: **OK**; explains none of (a)(b)(c). The one thing this cannot rule out is the device
side: whether the ROM re-reads the context after the ROM_START write — identical to the reference.

## B7 Power and idle

Nothing puts the device or its parent into D3 while the driver starts: there is no idle
detection in the PCI bus driver or in NDIS (no `PoRegisterDeviceForIdleDetection` in either;
60idle.c is a stub: `NdisMIdleNotificationComplete`/`Confirm` do nothing, 60idle.c:16-30); a Dx
IRP reaches the PDO only on a system sleep or an explicit set-power (pdo.c:7019-7060). The link
is never reprogrammed (B1). **The parent port:** the PCI FDO never writes BUS_MASTER into a
bridge's COMMAND (no `PCI_ENABLE_BUS_MASTER` in fdo.c/pci.c; `PciDecodeEnable` touches IO and
MEMORY only, config.c:229-236), so the root port's bus-master bit is whatever the firmware left.
Windows' PCI driver sets it at bridge start; Linux sets it in `pci_setup_bridge`. An inference
says it is set on the device under test: the ROM loaded the IML from host memory at 46 ms in
image #4, which needs the port to forward reads upstream — but that inference rests on the cause
bit meaning "IML done". INFO_NEEDED; proposed diagnostic for image #6: one DBGPRINT in
`PdoStartDevice` of the parent bridge's COMMAND register. Verdict: **risk** (unknown, not a
deviation); explains (a) and (b) if clear.

## B8 The NDIS 6 start contract

NDIS calls `MiniportInitializeEx` synchronously from the START path with the translated resource
list (60adapter.c:1015-1071); the miniport runs to completion (ours: up to ~5 s on a failed
boot); protocols are bound only afterwards (2100-2110) and OIDs can arrive only after a bind;
`Ndis6RestartDriverStack` (2110) then calls `MiniportRestartEx`. No `MiniportPause` during
bring-up, no reset, no OID before the firmware has booted; the CheckForHang timer exists only for
drivers that register a handler (1095-1100; ours does not). The miniport's `IwlMiniportPauseEx`
only drains its own queue (iwlbe.c:471-485). Verdict: **OK**; explains none of (a)(b)(c). Not
found: a PnP timeout on a long START (INFO_NEEDED only if the 5 s wait ever grows).

## Summary

| item | verdict | (a) before ALIVE | (b) no frames | (c) instability |
|---|---|---|---|---|
| B1 config space | OK | no | no | no |
| B2 interrupts | **deviation**: bus MSI-X, device MSI | no (poll sees ALIVE) | **plausible** | yes (poll only) |
| B3 DMA memory | OK; **risk**: an enabled IOMMU | yes if enabled | yes if enabled | yes |
| B4 SG DMA | OK | no | no | no |
| B5 timing | OK, coarser | no (longer START when not ready) | no | no |
| B6 ordering | OK | no | no | no |
| B7 power/idle | **risk**: parent port's bus master unknown | yes if clear | yes if clear | no |
| B8 NDIS start | OK | no | no | no |
