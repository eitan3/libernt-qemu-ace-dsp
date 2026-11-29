# WIFI-5 Part A — the first-boot path, reference versus ours (2026-11-29)

Branch `network_be200_wifi` at `4592bdfe08e`, tree clean, nothing edited. Reference: Linux
`torvalds/linux` `f93eb7cfc4bf` (`refs/net/` of the plan repo), GPL-2.0 OR BSD-3-Clause. Ours:
`drivers/network/dd/iwlbe/` at the tip. Every row is in the order the device sees it. "WIFI-4 A"
means the WIFI-4 README's Phase A reading (evidence/2026-11-29-wifi4/README.md) already carries
the derivation. Verdict: **same** (same register, same value, same order) / **differs** / **n/a**
(not applicable to this family) / **unknown** (cannot be told from the code).

File names: `trans.c`, `trans-gen2.c`, `ctxt-info-v2.c`, `ctxt-info.c`, `rx.c`, `tx-gen2.c`,
`internal.h`, `utils.h`, `drv.c` are the reference's `pcie/` files; `mvm/fw.c`, `mvm/ops.c`,
`iwl-csr.h`, `iwl-trans.h`, `cfg/bz.c` the reference's; `trans.c`, `ucode.c`, `iwlboot.h`,
`iwlhw.h`, `iwlbe.c` (unprefixed) are ours.

| # | step | reference (value, file:line) | ours at 4592bdfe08e (value, file:line) | verdict |
|---|---|---|---|---|
| A1 | bus master + memory decode | `pcim_enable_device`, `pci_set_master` (drv.c:1166-1170) | the bus at START_DEVICE writes COMMAND = BM+MEM+INTX_DISABLE (OS: pdo.c:5900-5941); the driver re-reads COMMAND and adds the bits only if missing (trans.c:103-110) | same (ours redundant) |
| A2 | BAR0 mapping | `pcim_iomap(pdev, 0, 0)` (drv.c:1178) | `NdisMMapIoSpace` of the first memory descriptor, length capped at 0x4000 (trans.c:81-84, 113-117) | same (16 KiB covers CSR 0x000-0xFFF and the MSI-X block at 0x2000) |
| A3 | hw_rev / hw_rf_id | `readl(CSR_HW_REV)`, 0xFFFFFFFF fails (drv.c:1185-1189); rf_id read in `_iwl_pci_probe` (not re-read here) | `CSR_HW_REV` and `CSR_HW_RF_ID` read after mapping; 0xFFFFFFFF fails (trans.c:131-137) | same |
| A4 | DMA address width | 64-bit mask for gen2 (`dma_set_mask_and_coherent(DMA_BIT_MASK(64))`, trans.c:3878-3887) | the NDIS adapter takes `NDIS_SG_DMA_64_BIT_ADDRESS` (trans.c:54-57) and is created Master+SG+Dma64BitAddresses (60io.c:183-197); the HAL then allows any address with a 4 GB boundary (dma.c:471-480, 1258-1261) | same |
| A5 | link state / ASPM | `pci_disable_link_state(L0S\|L1\|CLKPM)` only when `!pcie_l1_allowed`; for BZ it is allowed (cfg/bz.c:26) so nothing is written (trans.c:3867-3876); `apm_config` reads LNKCTL and DEVCTL2, writes nothing (trans.c:216-220) | nothing written | same |
| A6 | PCI RETRY_TIMEOUT (cfg 0x41) = 0 | trans.c:3891 | not written | differs (benign: PCI retry timer, no boot role; the firmware's value is unknown) |
| A7 | interrupt capability | MSI-X with 2..n vectors (trans.c:1627-1635), else MSI via `pci_enable_msi` (1672); INTx disabled by the OS | the bus enables **MSI-X with 1 entry** when the function has the capability and the INF's MSISupported=1 (pdo.c:1164-1187, 5702-5732, 5831-5842; netiwlbe.inf:43-47); the miniport's `NdisMRegisterInterruptEx` only connects that vector (60io.c:1172-1237) | **differs** — the reference never runs MSI-X with one vector; with MSI-X it sets UREG_CHICK bit 25 and maps the causes (see B8) |
| A8 | interrupt handlers connected before start_hw | trans.c:3917-3934 (before `iwl_op_mode_drv_start`) | `IwlRegisterInterrupt` before `IwlHardwareInitialize` (iwlbe.c:340-348) | same |
| A9 | interrupts masked before the reset | `iwl_disable_interrupts` at alloc: INT_MASK=0, INT=0xFFFFFFFF, FH_INT_STATUS=0xFFFFFFFF (trans.c:3894; internal.h:895-907) | the same three writes after `IwlApmInit` (trans.c:216-223, 321) | differs in position (after the reset instead of before); same effect, no handler can run before the rings exist (WIFI-3: IntMask 0 until rings exist) |
| B1 | prepare card hw | `iwl_pcie_set_hw_ready`: HW_IF_CONFIG bit 22 PCI_OWN_SET, poll 50 µs, then MBOX_SET bit 5 OS_ALIVE (trans.c:524-541); on failure DBG_LINK_PWR_MGMT bit 31 + usleep 1-2 ms; 10 × (HW_IF_CONFIG bit 27 WAKE_ME, 150 ms of 200-1000 µs polls) + msleep 25 (558-592) | `IwlSetHwReady`: bit 22, `IwlPoll` 50 µs in 10 µs stalls, bit 5 of CSR_MBOX_SET (trans.c:236-247); bit 31 of 0x250 + `IwlSleep(1)`; 10 × (bit 27, 150 × (`IwlSetHwReady` + `IwlSleep(1))) + `IwlSleep(25)` (249-276) | same values; **differs in timing**: `IwlSleep(1)` is one clock tick (15.6 ms at the default 64 Hz rate, clockint.c:399-411, rtctimer.c:23-26), so the not-ready worst case is ~25 s against the reference's ~1.75 s; the ready-at-once path is identical |
| B2 | persistence bit | `iwl_trans_pcie_clear_persistence_bit`: default case returns 0 for BZ (trans.c:1747-1776) | nothing | n/a (same) |
| B3 | software reset | GP_CNTRL bit 31 BZ_SW_RESET + usleep 10-20 ms, then `prepare_card_hw` again (trans.c:78-95, 1816) | bit 31 + `IwlSleep(15)`, then `IwlPrepareCardHw` (trans.c:278-285, 314-317) | same |
| B4 | gen2 apm init | GIO_CHICKEN_BITS bit 23 L1A_NO_L0S_RX (0x00800000, iwl-csr.h:450; trans-gen2.c:35-36), DBG_HPET_MEM 0xFFFF0000 (39), HW_IF_CONFIG bit 19 HAP_WAKE (45-46), CSR_GIO bit 1 L0S_DISABLED (apm_config, trans.c:214) | GIO_CHICKEN_BITS bit 23 (named DIS_L0S_TIMER, iwlhw.h:113; same bit), HPET 0xFFFF0000 (114), bit 19 (111), CSR_GIO bit 1 (114); trans.c:289-292 | same (LNKCTL/DEVCTL2 reads not done: they only set two software flags) |
| B5 | activate NIC | GP_CNTRL bits 21 BZ_MAC_ACCESS_REQ + 6 BZ_MAC_INIT; poll bit 20 MAC_STATUS for 25 000 µs (trans.c:4354-4358, 4373) | bits 21 + 6, `IwlPoll` bit 20 for 25 000 µs (trans.c:294-300) | same |
| B6 | NIC access grab / release | bit 21 set, udelay 2, poll bit 20 masked for 15 000 µs; release clears bit 21 (trans.c:2373-2382, 2404) | `IwlGrabNicAccess`: bit 21, 2 µs stall, poll bit 20 for 15 000 µs; `IwlReleaseNicAccess` clears bit 21 (trans.c:179-197) | same (not serialized: WIFI-3 R3) |
| B7 | peripheral window | HBUS_TARG_PRPH_WADDR = (addr & 0xFFFFFF) \| (3 << 24), then WDAT (trans.c:1926-1931); UMAC peripherals add 0x300000 (iwl-trans.h umac_prph, cfg/bz.c:87) | the same encoding (trans.c:205-206, 613-614, 621-622); `IWL_UMAC_PRPH_OFFSET` 0x300000 (iwlhw.h:165) | same |
| B8 | interrupt mode in the device | UREG_CHICK: bit 24 MSI_ENABLE when not MSI-X, else bit 25 MSIX_ENABLE + `iwl_pcie_map_rx_causes`/`map_non_rx_causes` (trans.c:1137-1166; iwl-prph.h:456-457) | UREG_CHICK bit 24 always (trans.c:301) | **differs**: with the bus's MSI-X (A7) the device is told MSI mode; the reference never mixes the two |
| B9 | rf-kill interrupt | INT_MASK = bit 7 RF_KILL (trans.c:1834; internal.h:1087-1094); `iwl_pcie_check_hw_rf_kill` (1842) | INT_MASK = bit 7 (trans.c:322-323); the radio switch logged from GP_CNTRL bit 27 (324-326) | same |
| B10 | DMA clock / L1-active (APMG) | only in the pre-gen2 `iwl_pcie_apm_init` (trans.c:303-315); gen2 does none | nothing | n/a |
| C1 | start_fw: prepare card hw | trans-gen2.c:517 | trans.c:967 | same |
| C2 | rf-kill int, CSR_INT=0xFFFFFFFF, mask 0, synchronize, rf-kill check | trans-gen2.c:523-542 | `IwlDisableInterrupts` (mask 0, INT and FH_INT cleared) (trans.c:971); no rf-kill re-check | same effect (the init firmware runs in rf-kill anyway, trans-gen2.c:294-295) |
| C3 | clear the rf-kill handshake bits | two writes to CSR_UCODE_DRV_GP1_CLR: bit 1 RFKILL, bit 2 CMD_BLOCKED (trans-gen2.c:553-555) | one write with bits 1 + 2 (trans.c:972) | same (write-1-to-clear) |
| C4 | CSR_INT = 0xFFFFFFFF again | trans-gen2.c:558 | not repeated (C2 wrote it) | same effect |
| C5 | apm init again | unconditionally in `gen2_nic_init` (trans-gen2.c:268) | only when `!DeviceEnabled` (trans.c:974-978); skipped on the first boot | differs (position); B4/B5 ran ~ms earlier in `IwlStartHardware` |
| C6 | `iwl_mvm_nic_config` | returns at once for AX210 and later (mvm/ops.c:96-97) | nothing | n/a |
| C7 | interrupt coalescing byte | CSR_INT_COALESCING (0x004) = IWL_HOST_INT_TIMEOUT_DEF 0x40 (rx.c:1193; iwl-csr.h:572) | `IwlWrite8(0x004, 0x40)` (trans.c:990; iwlhw.h:148) | same |
| C8 | rx rings allocated | free ring 8192 × 16 B = 131 072, used ring 8192 × 4 B = 32 768, rb_stts (rx.c:726-749; num_rbds doubled for AX210+, iwl-trans.h:1164-1175) | the same sizes (trans.c:431-433; `IWL_RX_RING_SIZE` 8192, iwlbe.h:60) | same sizes; cache differs: `dma_alloc_coherent` (write-back on x86 Linux) versus `MmNonCached` (uc, pte.c:45-46) — deliberate (WIFI-4 B6) |
| C9 | rx queue state before the kick | read = write = write_actual = 0, rb_stts zeroed, no restock and no write pointer until ALIVE (rx.c:1119-1125, 1190-1200; WIFI-4 A) | the free ring is filled with 504 entries and `RxWrite` = 504 in host memory, but no receive register and no write pointer before ALIVE (trans.c:499-519, 986-989, 1900-1901) | differs in memory content, same device-visible state (the device's free-ring write index is never written before ALIVE) |
| C10 | command queue | `iwl_txq_gen2_init(cmd_queue, max(32, min_txq_size 128))` (trans-gen2.c:262-263, 280; tx-gen2.c:1150-1187; cfg/bz.c:41); TFH TFDs 256 B (trans.c:3784-3787) | 128 TFDs of 256 B, id 0, ready (trans.c:981-983; iwlhw.h:270, 335) | same |
| C11 | byte-count table | `TFD_QUEUE_BC_SIZE_BZ` entries × 2 B per queue (trans.c:3806-3814) | 4096 entries × 2 B (iwlhw.h:273-275) | differs; not used before ALIVE (the table is handed to the firmware afterwards) |
| C12 | shadow registers | CSR_MAC_SHADOW_REG_CTRL = 0x800FFFFF (trans-gen2.c:284) | 0x800FFFFF (trans.c:991; iwlhw.h:117) | same |
| C13 | prph scratch: version | {0, (u16)hw_rev, sizeof(struct)/4 = 1724/4 = 431} (ctxt-info-v2.c:162-165) | {0, HwRev & 0xFFFF, `IWL_PS_SIZE`/4 = 431} (iwlboot.h:124-126; iwlhw.h:249) | same |
| C14 | prph scratch: control flags | RB_SIZE_4K (bit 16) when rx_buf_size is 4 K \| MTR_MODE (bit 17) \| MTR_FORMAT_256B (0x000C0000) (ctxt-info-v2.c:124-142, 167-168) = 0x000D0000; IMR/SCU flags only when configured (170-179) | 0x000D0000 (iwlboot.h:127-128; iwlhw.h:250-252) | same |
| C15 | prph scratch: free ring | rbd_cfg.free_rbd_addr = rxq->bd_dma (ctxt-info-v2.c:187-188) | `IWL_PS_RBD` = the free ring's address (iwlboot.h:129; trans.c:953) | same |
| C16 | prph scratch: hwm_cfg (debug monitor) | zero unless a monitor buffer exists (ctxt-info-v2.c:33-58, 190-191) | zero (iwlboot.h:123) | same |
| C17 | prph scratch: step_cfg | mbx_addr_0/1 from the firmware's UEFI step table when present (fw_uefi.c:412-425), else 0 | 0 (iwlboot.h:123) | differs only when the platform's firmware provides the table; INFO_NEEDED |
| C18 | prph scratch: DRAM map | umac_img / lmac_img / virtual_img in image order, 64 entries each (ctxt-info.c:85-167; ctxt-info-v2.c:202) | `IWL_PS_DRAM_UMAC/LMAC/VIRTUAL`, 64 entries (iwlboot.h:130-138; trans.c:934-950) | same |
| C19 | firmware image blocks | `dma_alloc_coherent` per section, a block crossing 4 GB is reallocated (ctxt-info.c:13-47); paging kept until the device stops (141-164) | one non-cached common buffer per section, the HAL's 4 GB boundary (trans.c:557-580; dma.c:1258-1261); paging kept (trans.c:343-362) | same (cache differs as C8) |
| C20 | prph info page | PAGE_SIZE, zeroed (ctxt-info-v2.c:216-222) | PAGE_SIZE, zeroed (trans.c:462, 952) | same |
| C21 | context info: addresses | prph_info, prph_scratch (ctxt-info-v2.c:234-237) | `IWL_CI2_PRPH_INFO`/`_PRPH_SCRATCH` (iwlboot.h:166, 174; trans.c:956-958) | same |
| C22 | context info: scratch size | offsetofend(dram.common) = 1660 (ctxt-info-v2.c:251-253) | `IWL_PS_SIZE_COMMON` = 1660 (iwlboot.h:175; iwlhw.h:248) | same |
| C23 | context info: rx pointers | cr_head = rb_stts_dma, tr_tail = prph_info + PAGE/2, cr_tail = prph_info + 3·PAGE/4 (ctxt-info-v2.c:255-260) | the same three (iwlboot.h:167-169; trans.c:959-961) | same |
| C24 | context info: tx/rx rings | mtr_base = cmd queue dma, mcr_base = used ring dma (ctxt-info-v2.c:261-264) | the same (iwlboot.h:170-171; trans.c:956-957) | same |
| C25 | context info: sizes | mtr_size = ilog2(128) − 3 = 4, mcr_size = ilog2(8192) = 13 (ctxt-info-v2.c:265-268; iwl-fh.h:562, 592) | 4 and 13 (iwlboot.h:172-173; trans.c:960-961) | same |
| C26 | context info: version.config | zero (coherent allocation) | zero (iwlboot.h:165) | same |
| C27 | IML | `dma_alloc_coherent(iml_len)` + memcpy, 13 944 B (ctxt-info-v2.c:275-284) | one non-cached common buffer + copy (trans.c:963-968) | same (cache differs as C8) |
| C28 | diagnostic reads before the kick | none | `IwlLogPrphEcho`: grab NIC access, read UREG_CHICK and RFH_GEN_STATUS, release (trans.c:1000, 870-889) | **differs**: reads only, between the context build and the kick, where the reference touches no peripheral; candidate for removal (image #6 ablation) |
| C29 | load interrupt enabled | CSR_INT_MASK = ALIVE (bit 0) \| FH_RX (bit 31) = 0x80000001 (ctxt-info-v2.c:315; internal.h:1026-1047) | `CSR_INT_LOAD_MASK` = 0x80000001 (trans.c:1005; iwlhw.h:159) | same in MSI mode; the reference writes the hw/fh cause masks instead in MSI-X mode (internal.h:1048-1052) |
| C30 | CSR_CTXT_INFO_ADDR (0x118) | write64: low dword then high (ctxt-info-v2.c:318; utils.h:26-30) | low then high (trans.c:1006-1007) | same |
| C31 | CSR_IML_DATA_ADDR (0x120) | write64 (ctxt-info-v2.c:319) | low then high (trans.c:1008-1009) | same |
| C32 | CSR_IML_SIZE_ADDR (0x128) | iml_len (ctxt-info-v2.c:320) | `Fw.ImlLength` (trans.c:1010) | same |
| C33 | CSR_CTXT_INFO_BOOT_CTRL (0x000) \|= AUTO_FUNC_BOOT_ENA (bit 1) | ctxt-info-v2.c:322-323; fw/api/ctxt-info-v2.h:22 | trans.c:1011; iwlhw.h:112 | same |
| C34 | LTR | `iwl_pcie_set_ltr` writes nothing for BZ (trans-gen2.c:590, 417-464) | nothing | same |
| C35 | CSR_FUNC_SCRATCH (0x02C) = 0x01010101 | trans-gen2.c:592-595; iwl-csr.h:158 | trans.c:1013; iwlhw.h:116 | same (the reference also logs the old value) |
| C36 | ROM start | GP_CNTRL bit 7 (trans-gen2.c:596-597; iwl-csr.h:301) | bit 7 (trans.c:1022; iwlhw.h:124) | same |
| C37 | spin for the IML | only for AX210 (`keep_ram_busy`) (trans-gen2.c:604-605) | nothing | n/a |
| C38 | wait for ALIVE | notification wait on UCODE_ALIVE_NTFY, `MVM_UCODE_ALIVE_TIMEOUT` (mvm/fw.c:307-329); on failure the secure-boot CPU words and the TLV-68 PC table are logged (347-373) | `KeWaitForSingleObject` on the notification event in 300/1000/2000/3000/4000 ms slices then to 5 s (ucode.c:161-193); ALIVE is delivered by the ISR or by the worker's 10 ms poll (trans.c:1872-1875, 1895-1901); the same end lines (ucode.c:195-203; trans.c:1734-1762, 1788-1866) | differs in mechanism, same outcome (ALIVE is seen even without a delivered interrupt) |
| C39 | on ALIVE | free the context info and IML, keep paging, INT_MASK = `CSR_INI_SET_MASK`, rf-kill check (trans-gen2.c:376-403; iwl-csr.h:209-218); restock and the first write pointer (rx.c:1608, 1633, 2011-2017) | free the image and IML, keep paging, `CSR_INT_RUNTIME_MASK` = `CSR_INI_SET_MASK` + CT_KILL (bit 6) (trans.c:1029-1037; iwlhw.h:149-158); restock and the write pointer on the ALIVE cause (trans.c:1900-1901) | differs: one extra cause (CT_KILL) unmasked; harmless |

Open rows (not derived this round): A3's rf_id line in the reference; the UMAC pc-table
addresses' absolute form (taken from WIFI-4's reading); everything after ALIVE (PNVM, init
sequence) is WIFI-2/WIFI-3's.
