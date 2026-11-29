# WIFI-5 — evidence (2026-11-29)

**Read-only audit on the BE200's boot stall before ALIVE: the complete reference-versus-ours table
of the first-boot path, the kernel/OS-side audit of what a bus-master miniport gets, and the
decision table for the morning log of image #5 (`4592bdfe08e`). Nothing edited in the driver
tree, nothing committed on the branch.**

Branch `network_be200_wifi`, the LiberNT checkout, tip `4592bdfe08e` (seven Phase B commits on
`246b3da5912`, rebased on the upstream master `a7127133f7e`), tree clean at the start and at the
end. Reference: `refs/net/` of the plan repo (Linux `torvalds/linux` `f93eb7cfc4bf`), GPL-2.0 OR
BSD-3-Clause; definitions re-declared with a citation only, no Intel code ported.

## Headline

The register path from probe to ROM start is the reference's: 58 rows compared, 41 **same**,
13 **differs** (one real deviation in two rows, one timing difference, the rest position or
content), 4 n/a (Part A). The deviations that matter are on the OS side of the driver, not in the
register sequence:

1. **Interrupt mode (Part B B2).** The PCI bus enables **MSI-X with one entry** on any function
   that has the capability when the INF says `MSISupported=1` (pdo.c:5702-5732, 5831-5842), and
   the driver tells the device **MSI mode** (UREG_CHICK bit 24, trans.c:301). The reference never
   mixes the two. This cannot explain "no ALIVE" (the worker's 10 ms poll sees the causes), but
   it plausibly explains "no frames" and slow service after ALIVE — and the driver's log cannot
   tell whether any interrupt was ever delivered. Fix for image #6: `AllowMSIX=0` in the INF.
2. **Timing granularity (Part B B5).** `IwlSleep(1)` is one 15.6 ms clock tick here, so the
   card-not-ready loops take ~25 s at worst against the reference's ~1.75 s; the ready-at-once
   path is identical.

Three **risks** the code cannot settle: an IOMMU left enabled by the firmware (the OS has no
IOMMU code at all, so device DMA would go through stale firmware tables or be blocked), the
parent root port's bus-master bit (nothing in the PCI FDO ever sets it), and the firmware's UEFI
step table (ours writes `step_cfg` 0). Each has a log line or a one-line diagnostic attached.

Everything else the brief asked about is OK and proved: no writer of PCI_COMMAND can run while a
miniport starts (the "DisabledCommand" is STOP/REMOVE only); the LinkControl writes at
pdo.c:4764-4829 are an FLR's identity restore, no ASPM or link-speed change ever; D3 at
pdo.c:6113 is REMOVE-only; no idle detection anywhere; non-cached common buffers are strong
uncacheable (PCD|PWT, PAT entry 3, the PAT itself is never programmed); `MmGetPhysicalAddress`
is the bus address (identity, no translation, 4 GB boundary enforced); the SG path is registered
but never used (every frame is copied into UC shared memory); MMIO ordering is sound (volatile
accesses + a full barrier before every hand-off); NDIS sends nothing to the miniport during
`InitializeEx`.

## The three tables

| file | content |
|---|---|
| `part-a-first-boot-table.md` | 58 rows in device order, probe to ROM_START and the ALIVE wait, each with the reference's value and file:line and ours at `4592bdfe08e`: 41 same, 13 differs (A6 retry timeout, A7/B8 interrupt capability and mode, A9 and C5 position, B1 timing, C8/C19 cache, C9 free-ring memory content, C11 byte-count size, C17 step_cfg, C28 pre-kick peripheral reads, C38 wait mechanism, C39 an extra unmasked cause), 4 n/a; open rows listed at the end |
| `part-b-os-audit.md` | the 8 items (config space, interrupts, DMA memory, SG DMA, timing, ordering, power/idle, the NDIS start contract), each with the OS code line, the contract, a verdict and whether it explains (a) a pre-ALIVE firmware error, (b) no frames, (c) instability; a summary table at the end |
| `part-c-morning-log-decision-table.md` | every diagnostic line of image #5 with its healthy value (reference + the firmware file), the meaning of each bad value and the next action; the INFO_NEEDED list; the ranked hypotheses with the confirming/refuting line; the image #6 proposals |

Cross-check read (not copied): the emulator boot of image #5 with two e1000e adapters on a QEMU
hub, both link up at 1 Gb/s with receive DMA and transmit descriptors read;
`PciPdoEnableMsix MessageCount=5`, vectors 176/160/144/128/112, data = vector. It proves the
message path is programmed and delivers for a device whose mode matches its IVAR; it is not a
proof for a device told MSI mode while MSI-X is enabled, and QEMU has no cache model (no evidence
for the real device's buffers).

## INFO_NEEDED

1. The device's behaviour with MSI-X enabled and UREG_CHICK in MSI mode (MSI-X entry, INTx pin,
   or nothing) — decides B2's (b).
2. Whether VT-d / Kernel DMA Protection is enabled on the device under test (the OS has no IOMMU
   code; nothing here can tell) — B3.
3. The parent root port's PCI_COMMAND and D-state — B7 (inferred set by the IML load at 46 ms).
4. The encoding of `UMAG_SB_CPU_1/2_STATUS`, `CSR_IML_RESP_ADDR`, the prph-info `stage`/`ipc`/
   `sleep` words, and the TCM/RCM PC ranges — Part C.
5. Whether the platform's firmware provides the UEFI step table (Linux fills `step_cfg` from it;
   ours writes 0) — Part A C17.
6. Whether Linux iwlwifi brings the same BE200 up on the same machine (the decisive datum for
   the secure-boot hypothesis H5).
7. The reference's default `rx_buf_size` (assumed 4 K → control flags 0x000D0000 as ours).

## Ranked hypotheses for "no ALIVE" (the morning line that decides each)

| rank | hypothesis | confirms | refutes |
|---|---|---|---|
| H1 | the image blocks the device reads are not what the host wrote (cache, address width, 4 GB, IOMMU) | `fw sec:` letters ≠ `n`, `4gb-cross` ≠ 0, a block above 4 GB with `seen 0x2` then silence or `0x20`; `boot end rx:` used ≠ 0 with rb0 zero; `pc` in a data range | all `n`, cross 0, every block below 4 GB, `pc` in a code range |
| H2 | bus MSI-X + device MSI: no interrupt ever arrives, the poll does everything | `pci int:` msix ena 1, msi ena 0; an ISR count of 0 — cannot explain "no ALIVE" | `msi ena 1, msix ena 0`; a nonzero ISR count |
| H3 | the ROM never started (kick registers not seen, MAC not accessible, port not forwarding) | all `boot N ms:` zero, `pc` all zero, `chick 0xa5a5a5a5` or `0x00000000`, `gp` without bit 20 | any cause seen; `pc` in a code range |
| H4 | the UMAC ran and asserted (image #4's `0x2` then `0x20`) | `seen 0x20`, `boot state (error)` with `stage ≠ 0`, `pc` in UMAC code | `seen` stops at 0x2 with `stage 0` |
| H5 | secure boot never released the CPU | `pc` all zeros, `secboot` words non-zero, `stage 0` | `pc` in a code range; Linux booting the same device |
| H6 | the pre-kick peripheral reads perturb the device | ablation only (proposal 3) | unchanged without them |
| H7 | the parent port is not in D0 with bus master, or VT-d is on | parent COMMAND without bit 1 (proposal 5); `seen 0x0`, `HW_ERR` | parent COMMAND with bus master; Linux showing DMA addresses = physical |

## Proposed changes for image #6 (priority order, with the proof line)

1. `AllowMSIX=0` in the INF's hardware key (keep `MSISupported=1`): the legacy override is read
   after the standard key (pdo.c:1112-1113, 548-578) and `PdoStartDevice` takes the MSI branch
   (5734-5755, `PciPdoEnableMsi` 1404-1560, MSI-X disabled at 5875-5876); the next `pci int:`
   must read `msi ena 1, msix ena 0`. Alternative: implement the reference's MSI-X mode with one
   vector (UREG_CHICK bit 25 + the cause map, trans.c:1137-1166).
2. An `isr` counter in every `boot N ms:` line (InterlockedIncrement in `IwlIsr`, trans.c:1483):
   tells a delivered interrupt from the poll (B2).
3. Remove `IwlLogPrphEcho` from before the kick (trans.c:1000): the reference touches no
   peripheral between `gen2_nic_init` and ROM_START (trans-gen2.c:560-597).
4. Log the power-down notifications at a failed boot (WFPM_ARC1_PD_NOTIFICATION 0xA03044,
   WFPM_LMAC2 0xA033CC, WFPM_LMAC1 0xA0338C, SB_MODIFY_CFG_FLAG 0xA03088, CNVI_SCU_SEQ_DATA_DW9
   0xA27488): the reference prints these on an alive failure (mvm/fw.c:331-342, 363).
5. One DBGPRINT of the parent bridge's COMMAND register in `PciPdoStartDevice`: nothing in the
   PCI FDO ever sets bus master on a bridge (fdo.c/pci.c; config.c:229-236 touches IO/MEM only).
6. A registry/INF switch that declares the adapter without `NDIS_SG_DMA_64_BIT_ADDRESS` as the
   H1 ablation: `HalpGetAdapterMaximumPhysicalAddress` then returns 0xFFFFFFFF (dma.c:482-486)
   and every block lands below 4 GB.
7. Cosmetic: the `interrupt registered: MSI` text (trans.c:1680) names the wrong mode in MSI-X.

## What was not done

- Nothing ran on the device or in a VM; no host test was needed (no hypothesis required code to
  decide it). No compile. The emulator cross-check is Megan's run, read not copied.
- Part A's open rows: the reference's rf_id line, the PC-table addresses' absolute form (taken
  from WIFI-4), everything after ALIVE (PNVM, init sequence — WIFI-2/3).
- B3's PAT statement relies on the architectural default table (no PAT MSR write exists in the
  tree); a firmware programming a non-default entry 3 would change the UC verdict.
- The decision table's "healthy" values for `boot end pc:` use the firmware file's own
  destination ranges (tools-used/dstranges.py); the ROM's PC is not in the TLV-68 table.

## Inventory

`part-a-first-boot-table.md`, `part-b-os-audit.md`, `part-c-morning-log-decision-table.md`;
`tools-used/`: `show.sh` (numbered line ranges), `g.sh` (recursive grep under a fish shell),
`f.sh` (find by name), `dstranges.py` (the firmware file's section destination ranges and
TLV-68 table, read-only).
