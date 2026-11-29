# WIFI-8 — ALIVE reached, the driver fails right after it: explain, fix, diagnose

Branch `network_be200_wifi`, tip before this round 684b6652729, tip after 99bcd9f8ff8. Nothing pushed.
Evidence here: build logs (paths made relative), ctest, cppcheck outputs. No owner log lines, no
hardware identifiers.

## STEP 0

- `git stash push -u -m wifi6d-wip` -> "No local changes to save": the tree was already clean at
  07:51 (no edit of base/shell/explorer/trayflyouts.cpp present), so no stash was created; the two
  older stashes were not touched.
- `ps -eo pid,comm` showed no QEMU process: nothing to stop.

## Commits (each item its own commit)

| hash | item | line |
|---|---|---|
| d3a123fcc5b | 1 | The waiter prefers a delivered notification over a firmware error set afterwards (iwlwait.h, host unit iwlbe.wait); the worker services the receive rings before the `load:` line |
| 0869d164f71 | 3 | The alive wait samples the receive status word every millisecond for the first 300 ms (stall), logs the first closed count with the registers raw; each boot restock logs the write pointer read back; isr/dpc on the no-ALIVE line |
| 8be11d716f1 | 2 | The error-table addresses of ALIVE are recorded and the tables' first 16 words are logged raw on a firmware error (layouts INFO_NEEDED) |
| 99bcd9f8ff8 | 6 | The cache letter is read from the hardware page table through the kernel's self-map under an exception handler, `u` when unreadable, `-` for an absent block |

Item 4 is this report. Item 5: no code (see 4(a)/(b)).

## Gates (final snapshot 99bcd9f8ff8, all 8 units forced to recompile)

- `iwlbe.sys`: ninja rc=0, compile steps 8, link steps 1, warnings 0, errors 0; 434176 bytes
  (build-final.log).
- `ctest --test-dir /tmp/ht-e1a -R "iwlbe\.|ndis\."`: 15/15 passed, including the new iwlbe.wait
  (ctest-final.txt). The new unit also contains a model of the old waiter and asserts that the old
  one reports {notification, then error} as the error, so it discriminates.
- cppcheck on trans.c and ucode.c with the effective flags: 0 findings, 0 errors, at items 3, 2
  and 6 (cppcheck-*.txt).

## What the next image will print (so the log can be read)

Normal boot, in order (every line prefixed `IWLBE: ` by the debug print):

- `fw map: ctxt 0x…(X) scratch 0x…(X) info 0x…(X) iml 0x…+N(X) lmac0 0x…(X) umac0 0x…(X) paging0 0x…(X)`
  and `rx map: free 0x…(X) used 0x…(X) stts 0x…(X) rb0 0x…+N(X)`, `fw sec: … cache XXXX…`:
  X is now `n` (cache-disabled: PCD set), `w` (write-through only), `c` (cacheable) or `u` (the
  hardware entry could not be read or is not present); `-` when the block does not exist. All DMA
  blocks are allocated with Cached=FALSE, so the expected letter is `n` on every one; `c` would
  prove the memory is cached on this kernel; `u` means the self-map read faulted.
- `rx restock <ms> ms: wrptr 0x020001f8 read-back 0x… write 504 free0 id 1 pa 0x… frbdcb widx 0x… ridx 0x… isr N dpc N`
  — written right after the ALIVE-cause restock (504 rounded down to 8 is 0x1f8, with the
  receive queue's id 512 above bit 16 = 0x02000000, iwl-csr.h:558-559; 0xa5a5a5a5 in the frbdcb fields = the NIC access was not granted; the reference never
  reads those two registers on this path, so they come raw).
- `rx first closed <ms> ms: closed 0x00N count N int 0x… fh 0x… msix-hw 0x… msix-fh 0x… rfh 0x… chick 0x… msi-bit24 set|clear isr N dpc N`
  — the first 1 ms sample at which the status word's closed count is non-zero; `msi-bit24` says
  plainly whether UREG_CHICK bit 24 was set at that moment (not after the error).
- `rx frame 0: id 1 flag 0x00: 9c 00 00 20 01 00 00 c0 fe ca …` — up to 4 frames, first 16 bytes
  of each buffer as the CPU sees them.
- `rx closed <ms> ms: closed 0x00N count N int 0x… fh 0x…` — at most two more while the count changes.
- Then one of:
  - the race case: `load: int 0x02000000 …` then `firmware error, causes 0x02000000 GP_CNTRL 0x…`,
    `fw err tables: umac 0x… lmac1 0x… lmac2 0x…`, `fw err table umac @0x…: <16 words>`,
    `fw err table lmac1 @0x…: …`, `fw err table lmac2 @0x…: …` (raw words: the layouts are not in
    the pinned reference), `boot state (error): …`, and the boot continues: `firmware alive, sku …`,
    and the error surfaces at the next command or wait (`no ALIVE` is no longer printed for a
    delivered ALIVE). The PNVM/next command line follows and fails with the hardware error or
    `STATUS_DEVICE_NOT_READY`.
  - a real failure without a delivered ALIVE: `no ALIVE from firmware (0x…) isr N dpc N` then the
    boot-state lines as before.

Timing caveat (verified from the log, not assumed): every `KeWaitForSingleObject` timeout rounds
up to the clock tick, and the worker's 10 ms waits landed at 46/62/172/187/265 ms — within 1 ms of
multiples of 15.625 ms. So the "constant +265 ms" is the 17th tick, not a precise firmware timer,
and the old lines cannot resolve anything finer than ~15.6 ms. The new sampler stalls (one memory
read per millisecond, nothing else until the count changes) for the first 300 ms only, bounded by
IWL_RX_SAMPLE_MS; the stall runs at PASSIVE_LEVEL in the init thread and ends as soon as the ALIVE
is delivered, the error flag is set, or the window ends. After 300 ms the samples are the old
coarse ones.

## Proven / not proven

Proven (by the pin, by the code, or by the host unit):
- The race: the worker dispatched the ALIVE (NotifData held a valid UCODE_ALIVE_NTFY, rbid 1), then
  IwlReportError set FirmwareDead and signalled; the waiter's only test was the flag. The unit
  shows the old waiter returns the error for {notification, then error}; the new one returns SUCCESS.
- The reference posts no receive buffer and writes no write pointer before the kick (pcie/rx.c
  `_iwl_pcie_rx_init` 1081-1166: read = write = write_actual = 0, every buffer on rx_used;
  `iwl_pcie_gen2_rx_init` 1190-1200: "Restock will be done at alive"); the first post is the
  ISR's `iwl_pcie_rxmq_restock` on the ALIVE cause (pcie/rx.c 2005-2017), as ours.
- `MmIsAddressValid` answers from the memory manager's own tables (ntos/mm/nt/ntio.c:297-310 ->
  mint.h:140-150 MiTranslateCurrentAddress -> MiPtTranslate), which do not describe the hardware
  self-map; that is why every letter was `?`.
- MiCacheNone sets PCD|PWT in the leaf (ntos/mm/arch/amd64/pte.c:45-46); write-combined sets PWT
  only (47-48); the self-map bases are hardware.h:28-44 with index 493 (archdef.h:34), the same
  two constants the driver addresses.

Not proven:
- Whether the DMA memory is really non-cached on this kernel — the next `fw map` letters decide.
- The firmware error's cause: the tables are read raw; without fw/error-dump.h no field is named.
- Whether the firmware needs more than 504 free buffers (the reference posts ~4089 at ALIVE for
  this device, the reviewer's fact (2)); the count is a difference, but nothing shows the firmware
  withholds ALIVE for it — and in this log the ALIVE notification did arrive. Not applied.
- Why the frames reached the used ring only around the error sample. With the 15.6 ms sampling
  grid the old log cannot say whether they were written at ALIVE (+78..93 ms earlier) or at the
  error; the new 1 ms samples and the `rx restock` read-backs decide.
- That UREG_CHICK bit 24 was set when the frames landed (the old `chick 0x00000000` was read
  after the error).

## Item 4 — reference reading (pin f93eb7cfc4bf; file:line)

(a) Posting before the kick: none. `_iwl_pcie_rx_init` (pcie/rx.c:1081-1166) sets
read = write = write_actual = 0 (1112-1114), zeroes the status word, puts every rxb on rx_used
with vid = i+1 (1143-1152) and calls `iwl_pcie_rxq_alloc_rbs` (1154), which only moves pages onto
rx_free and counts them (431-488): no `restock_bd` (222-243, the only writer of the free ring), no
write pointer. `iwl_pcie_gen2_rx_init` (1190-1200) adds only the coalescing byte and says "We
don't configure the RFH. Restock will be done at alive". `iwl_pcie_gen2_nic_init`
(pcie/trans-gen2.c:259-286) calls that, the txq init and the shadow-register bit, nothing else.
So the ALIVE notification cannot be delivered before the host posts: the firmware's receive
engine has no free buffer until the host's ALIVE-time restock writes the free ring and
HBUS_TARG_WRPTR. The delivery order is: firmware raises the ALIVE cause -> host ISR restocks
(pcie/rx.c:2005-2017 "Alive notification via Rx interrupt will do the real work") -> firmware
sends UCODE_ALIVE_NTFY into the first buffer -> RX interrupt (CSR_INT bit 31 via
CSR_FH_INT_STATUS bits 16/17) -> `iwl_pcie_rx_handle`. Ours is the same order.

(b) How many, when, and the write-pointer rule: `iwl_pcie_rxmq_restock` (pcie/rx.c:246-288)
moves every rxb on rx_free into the free ring in list order (`iwl_pcie_restock_bd`: for AX210 and
later the 16-byte `iwl_rx_transfer_desc` with the address then the rbid, 222-235), then if
`write_actual != (write & ~7)` calls `iwl_pcie_rxq_inc_wr_ptr` (168-199): write_actual =
round_down(write, 8); for family >= BZ `HBUS_TARG_WRPTR = write_actual | HBUS_TARG_WRPTR_RX_Q(id)`
with `HBUS_TARG_WRPTR_RX_Q(q) (((q) + 512) << 16)` (iwl-csr.h:558-559). The count is
num_rx_bufs - 1 minus the allocator pool (the reviewer's fact (2): ~4089, write_actual 4088); ours is
504 / 504 with the same write form (iwlhw.h:318, trans.c). Whether the count matters is unproven.

(c) Between ALIVE and the PNVM doorbell: `iwl_mvm_load_ucode_wait_alive` (mvm/fw.c:286-420):
after the notification wait, `iwl_trans_fw_alive` (403) then `iwl_pnvm_load` (407) which parses
the PNVM sections, loads them to DRAM and sends PNVM_INIT_COMPLETE, waiting for its notification
(fw/pnvm.c; `iwl_pnvm_complete_fn` 24-41). Nothing in the host code has a timeout of ~100 ms
after ALIVE (the alive wait itself is 2 s, mvm/fw.c:28), and nothing in the reference says the
firmware starts a watchdog at ALIVE. The error time being "constant from the kick" is explained
by the sampling grid (15.625 ms): the error was seen at the 17th worker poll in both boots, so
the error could have occurred anywhere in 250..265 ms, and the ALIVE in 172..187 / 156..172; a
firmware watchdog relative to ALIVE is neither shown nor excluded by the reference -> the error
table decides. The reference shows no host-response watchdog of that kind.

(d) Interrupt mode on BZ in MSI mode: `iwl_pcie_conf_msix_hw` (pcie/trans.c:1137-1146): when
MSI-X is not enabled and mq_rx is supported and the device is enabled, the host writes
`UREG_CHICK = UREG_CHICK_MSI_ENABLE` (BIT(24), iwl-prph.h:455-456) through the umac prph. The
interrupts then come through CSR_INT (the ISR reads CSR_INT then CSR_FH_INT_STATUS, pcie/rx.c
1901-1960; the RX bits CSR_INT_BIT_FH_RX bit 31 with CSR_FH_INT_STATUS bits 16/17,
iwl-csr.h:196-226); the MSI-X cause registers (CSR_MSIX_HW_INT_CAUSES_AD / FH, iwl-csr.h:600-602,
632-645) are read only when msix_enabled (pcie/trans.c:3620-3625; pcie/rx.c:2373). The firmware
is told nothing about the mode through the context info or the scratch: UREG_CHICK is the device's
register, written by the host alone. Nothing in the reference explains an RX interrupt that does
not arrive after frames were written; the new `rx first closed` line (int/fh raw, chick read
back, isr/dpc) is the diagnostic for it.

(e) Decodes, headers only:
- `RFH_GEN_STATUS_AX210 = 0xff000040`: iwl-fh.h:359-384 defines bit 29 RBD_FETCH_IDLE, bit 30
  SRAM_DMA_IDLE, bit 31 RXF_DMA_IDLE: the receive engine was idle (no RBD fetch, no SRAM->DRAM,
  no RXF->DRAM transaction) when read after the error. Bits 24-28 and bit 6 set: no definition in
  the pinned header -> INFO_NEEDED. (The brief's 0xA09808 is `RFH_GEN_STATUS`, the pre-AX210
  address, iwl-fh.h:380; the reference reads 0xA07824 for AX210 and later, pcie/rx.c:151.)
- `secboot1 0x00010017 / 0x00010019`, `secboot2 0x00000b03`: the reference defines only the
  addresses (UMAG_SB_CPU_1_STATUS 0xA038C0, CPU_2 0xA038C4, iwl-prph.h:403-404) and prints the
  raw values (mvm/fw.c:349-358); no bit is defined anywhere in the pinned tree -> INFO_NEEDED.

## INFO_NEEDED (exact names, at the pin)

- `drivers/net/wireless/intel/iwlwifi/fw/error-dump.h` — included by fw/dbg.h:15, absent from the
  pinned set: `struct iwl_umac_error_event_table*`, `struct iwl_error_event_table` (the layouts
  the raw words of `fw err table` follow).
- `drivers/net/wireless/intel/iwlwifi/fw/dbg.c` — `iwl_fw_dump_umac_error_log` /
  `iwl_fw_dump_lmac_error_log` (called from `iwl_fw_error_collect`, mvm_ops.c:1989-2003): which
  fields are read, which version table is chosen for this family, and the stack frames.
- A header defining the bits of `UMAG_SB_CPU_1_STATUS` / `UMAG_SB_CPU_2_STATUS` and of
  `RFH_GEN_STATUS_AX210` bits 24-28 and 6 (not in iwl-prph.h / iwl-fh.h at the pin).

## Slips

- One edit (four literal `'?'` -> `'-'` in trans.c) was made with sed instead of the file tool;
  verified by grep afterwards (0 `'?'` left).
- The first item-1 commit message was truncated by the shell quoting and amended (my own
  unpushed commit, made a minute earlier) through the git tool: d3a123fcc5b.
