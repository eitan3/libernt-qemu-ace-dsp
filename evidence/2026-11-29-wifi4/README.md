# WIFI-4 — evidence (2026-11-29)

**Phase A (read-only) and Phase B (seven commits) on the BE200's boot stall before ALIVE: the
receive engine is now the firmware's to configure (the reference's behaviour), the common buffers
are non-cached as asked, the receive ring is the reference's size, and the boot carries a bounded
diagnostic trace. Image #5 is built from the tip, `87a8fdf3c5d`.**

Branch `network_be200_wifi`, checkout of the LiberNT tree, tip `87a8fdf3c5d` (seven commits on
`246b3da5912`), tree clean, nothing pushed. Reference: `refs/net/` of the plan repo (Linux
`torvalds/linux` `f93eb7cfc4bf`), GPL-2.0 OR BSD-3-Clause; definitions re-declared with a citation
only, no Intel code ported.

## The device's last boot (image #4) and what it said

`13.945` hw_rev 0x472 (gl-c0), rf_id 0x112200 (fm-c0); `14.148` hardware started; `14.367`
CSR_INT 0x2 at 46 ms after the kick (bit 1: WAKEUP, and `MSIX_HW_INT_CAUSES_REG_IML` of iwl-csr.h
is the same bit); `14.523` CSR_INT 0x20 at 203 ms (bit 5, defined nowhere in CSR_INT; in the MSI-X
hardware causes register bit 5 is `MSIX_HW_INT_CAUSES_REG_SW_ERR_BZ`, the BZ family's uCode error,
iwl-csr.h:637, handled as "Microcode SW error detected" in pcie/rx.c:2372-2392); the boot-stage
mirror never changed; no frame ever landed (used-ring tail 0); the receive-register read-back was
unrelated values (registers the reference never reads back).

Phase A's reading: the firmware runs (the ROM loads the IML at 46 ms) and the UMAC errors about
160 ms later during its early init; the one device-visible state the reference never presents at
boot was our pre-kick receive-engine programming and write pointer. The reference on this family
touches no receive register: `iwl_pcie_gen2_rx_init` (pcie/rx.c:1190-1199) "We don't configure the
RFH. Restock will be done at alive, after firmware configured the RFH"; the firmware takes the
rings from the peripheral scratch's `rbd_cfg` and the context information (pcie/ctxt-info-v2.c:
187-188, 267-268); the first write pointer goes out on the ALIVE cause (pcie/rx.c:2011-2017).
Megan's verification added the second deviation: every common buffer was mapped write-back cached
(the NDIS 6 bridge hard-coded FALSE, the HAL ignored the flag and mapped `MmCached`), so a device
reading with No-Snoop could read stale DRAM under our images.

## Commits (`commits.txt`)

| hash | what |
|---|---|
| `ae1c58f2a37` | [IWLBE] Boot diagnostics: the memory map, the receive configuration and the boot's end state (B1) |
| `eebf666a35f` | [HAL] HalAllocateCommonBuffer honours CacheEnabled (B6a) |
| `783eef01bb7` | [NDIS] The NDIS 6 bridge passes the caller's Cached flag to the common buffer (B6b) |
| `49b2131b7d9` | [NDIS] NdisMAllocateSharedMemory's note states what the flag does (B6c) |
| `13a71f9bbba` | [IWLBE] The receive engine is the firmware's: no host receive register, the first write pointer at ALIVE (B4) |
| `e7c8aa0d7e4` | [IWLBE] The boot snapshot leaves the peripherals alone while the firmware boots; the load status word goes (B5) |
| `87a8fdf3c5d` | [IWLBE] The receive ring holds the reference's 8192 descriptors (B7) |

## What the next boot prints (about 30 lines, none longer than the debug print's 512 bytes)

- `fw map:` the addresses handed to the ROM (context, scratch, info, IML and its size, the first
  LMAC/UMAC/paging block), each with the cache type its mapping received, read from the page
  table entry (the x64 kernel's self-mapped page tables, PDE then PTE; PCD bit set = 'n');
  `fw sec:` every image block's address and size in lines of sixteen, then the aggregate: blocks,
  bytes, blocks crossing a 4 GB boundary, the smallest base alignment, one cache letter per block.
- `rx map:` the rings and the first buffer with cache types, buffers posted, ring 8192, cb 13;
  `rx cfg:` the scratch's control block and the context information as written.
- `prph echo:` before the kick: UREG_CHICK (bit 24 expected, the MSI mode written at init),
  RFH_GEN_STATUS in the AX210 address space (bit 31 expected: receive DMA idle), the last LTR
  message, the hardware causes register (0x2808), GP_CNTRL.
- `boot N ms:` at 0.3, 1, 2, 3, 4 s: CSR_INT, the causes seen so far, the hardware causes register,
  GP1, the IML response, the used-ring tail, the peripheral-information page (memory only).
- at the end of an unsuccessful wait (5 s now): `boot state (no ALIVE)` (the secure-boot CPU
  words, the page's stage, IPC and sleep words, the IML response), `boot end pc:` the program
  counters of the image's own table (TLV 68: UMAC 0x00d05c18, LMAC1 0x00d05c20, LMAC2 0x00d05c24,
  UMAC1, TCM1, RCM1, RCM2), `boot end rx:` the status word, the first four used entries, the first
  16 bytes of the first buffer, `pci int:` the MSI and MSI-X capabilities with their message
  control (enabled, masked), i.e. which mode the bus really gave.

The two reads that decide the Phase A question: `hw` in the boot lines (0x20 when the bit-5 cause
appears confirms `SW_ERR_BZ`; 0x2 is the IML/WAKEUP cause) and `boot end pc` (whether the CPUs run
and where they stand). A successful boot prints ALIVE and no end lines.

## Gates (per commit, in `host/`)

| gate | result | file |
|---|---|---|
| build, named targets, touched units recompiled, `CCACHE_DISABLE` | every commit 0 warnings 0 errors: iwlbe.sys 8 compile steps (b1, b4, b5, b7), hal.dll 18 (b6a), ndis.sys 42 (b6b, b6c); final tree iwlbe.sys + hal.dll + ndis.sys 68 compile steps, 3 links | `host/build-gates.txt`, `host/build-final-ninja.log` |
| `ctest --test-dir <host build> -R "iwlbe\.\|ndis\."` | 11 of 11 at b1, b4, b5, b7 (the final tree): ndis.rnr, ndis.poll, ndis.rtl8125, ndis.nvnet_rx_burst, ndis.vmxnet3_rx_burst, ndis.e1000_interrupt_rearm, ndis.miniport_characteristics, iwlbe.bus (3 tests), iwlbe.ctxt, iwlbe.fwparse (5 tests), iwlbe.bus_glue | `host/ctest-*.txt` |
| cppcheck 2.22 (the gate's define set) | 0 findings in every touched unit after its change: trans.c, ucode.c, fwparse.c, t_fwparse.c, t_bus.c, t_ctxt.c, 60io.c, memory.c; hal/halx86/generic/dma.c: 0 in the changed lines, one pre-existing portability finding at :2678 ((PVOID)2 of the original import), left as is; a probe with an injected uninitialized read is found at its line in dma.c and 60io.c (the analysis of those units is live) | `host/cppcheck-*.txt` |
| golden tests of the new parser | the TLV-68 table: the shipped image's seven registers pinned (names and addresses), a partial entry dropped, a short table empty, the cap held; 5 mutants killed (entry size, address offset, whole-entry bound, the TLV type, the cap) | `host/fwparse-mutations.txt`, `host/fwparse-mutant-*.out`, `host/iwlbe_fwparse-direct-run.txt` |
| the bus after the receive sequence went | iwlbe.bus 3 tests, iwlbe.bus_glue PASS on the new tree | `host/iwlbe_bus-direct-run.txt`, `host/ctest-b7.txt` |

Typo, reported not rewritten (history is not rewritten): the B7 commit body cites "pcse/rx.c:726";
the file is pcie/rx.c:726.

## What was not done, and what the next boot decides

- INFO_NEEDED items of Phase A stay open: the meaning of the secure-boot CPU words, the IML
  response, the reset value of GP1, who writes the boot-stage mirror, whether CSR_INT bit 5 in
  MSI mode is SW_ERR_BZ (the boot lines' `hw` field answers this on the next boot), and which PCIe
  capability the bus enabled (the `pci int` line answers this).
- If the next boot still ends without ALIVE: the `boot end pc` line says whether the UMAC ran;
  the `cache` letters say whether the non-cached mappings reached the device (`n` expected on
  every block after B6); `pci int` says whether the device is in MSI-X mode while UREG_CHICK says
  MSI, which would be the next host-side deviation to remove.
- The receive ring's closed counter keeps the reference's 12-bit read of the status word
  (pcie/rx.c:1520-1528), so indices 4096..8191 alias as in the reference.

`tools-used/`: the build gate, the host tests, the cppcheck gate and its rule-based variant with
the liveness probe, the TLV-68 mutations, the TLV scan of the image, the summaries.
