# WIFI-7: every firmware command and notification the driver uses after ALIVE, byte by byte

Branch `network_be200_wifi`, base `b0090984fb2`, six commits, tree clean at the tip `079bbab4002`,
nothing pushed. No VM round; no device output: every "ours" below is what the code sends or
parses, every "reference" is the Linux `torvalds/linux` f93eb7cfc4bf tree of `refs/net/`. The
reference sizes and offsets in this file are the compiler's, from the reference headers included
unchanged through a symlinked mirror (`tools-used/sizecmd.c`, `tools-used/shim/`,
`logs/reference-struct-sizes.txt`); the image's declared versions are re-derived from the shipped
file (`tools-used/decode.py`, and in-tree by the `iwlbe.fwparse` host test) and agree with
`firmware-gl-c0-fm-c0-c109-cmd-versions.txt` on every row.

## Headline

Of the 29 rows, 23 were already byte-identical to the reference struct of the declared version,
not parsed, or not used (software crypto, no NVM read); 5 differed and are fixed, one commit each:
the ALIVE SKU id read 8 bytes early (so no PNVM section could ever match), the init flags, the
missing NVM_ACCESS_COMPLETE, the MCC response header made version-dependent, and the wide header's
group byte on every legacy command (0 where the reference sends 1). One order difference is fixed
(SCAN_CFG last of its three) and one value is left as a decision (POWER_TABLE).

## Commits

| # | Commit | Row | Change |
|---|--------|-----|--------|
| 1 | `c4c4b3a98f3` | UCODE_ALIVE_NTFY 8 | `IWL_ALIVE_SKU_ID` 108 -> 116 (struct iwl_alive_ntf VER_8). Host test `iwlbe.cmds` (new, `t_cmds.c`) pins it; with 108 it does not compile. |
| 2 | `949990898c6` | TLV 48 | `IwlParseFirmware` keeps the 244-entry table (`IWL_CMD_VERSION`); `IwlFirmwareCmdVer` / `IwlFirmwareNotifVer` (group 0 looked up under 1, fw/img.c:44); `IwlSendCommand` refuses a command whose declared version differs from the one its structure was written for, one line naming command and both versions (`IwlCommandVersions`); TX_CMD and the parsed notifications logged the same way once per boot; the ALIVE SKU id read from notification version 6 on; the MCC response header by declared version (24 from 8, else 20 with capability 89, else 16). Tests: `t_fwparse.c` (2 new tests), `t_cmds.c` pins every size and offset of 12 commands and 2 notifications; 7/7 mutation rows. |
| 3 | `1af69a2dd5f` | INIT_EXTENDED_CFG, NVM_ACCESS_COMPLETE | init_flags `BIT(IWL_INIT_NVM)` (was PHY alone) and `NVM_ACCESS_COMPLETE` sent between it and the PHY configuration: the reference's unified sequence for a device without `tx_with_siso_diversity` (mvm/fw.c iwl_run_unified_mvm_ucode; cfg/bz.c iwl_gl_mac_cfg). On the assigner's mid-turn ruling. |
| 4 | `ebcee8d889c` | command header | a legacy command's wide header carries group 1 (`IWL_CMD_HEADER_GROUP`), as `iwl_trans_send_cmd` rewrites it (iwl-trans.c:322-325, DEF_ID). |
| 5 | `c1d71835cc3` | order | SCAN_CFG sent after POWER_TABLE and MCC_UPDATE (mvm/fw.c iwl_mvm_up), not before. |
| 6 | `079bbab4002` | log | the `wfpm:` line's labels are the reference's: `umac lmac2 lmac1 auth-key0 cnvi-dw9`. |

## Part 1: the table

Declared versions are the image's (cmd/ntf, `99` = not declared). "Reference" is the struct of
exactly the declared version with file:line in `fw/api/`, size and the offsets the driver writes or
reads; "driver" is `iwlhw.h`'s constant (size, offsets). Verdict: same / differs (fixed in #) /
cannot be told.

| Command (group, id) | Declared | Reference struct | Driver | Verdict |
|---|---|---|---|---|
| UCODE_ALIVE_NTFY (0, 0x01) | 99/8 | `iwl_alive_ntf` alive.h, UCODE_ALIVE_NTFY_API_S_VER_8: 152 B; status 0, flags 2, lmac_data[2] 4 (lmac_alive 48 B: 8 debug addrs), umac_data 100, **sku_id 116**, imr 128, platform_id 144 | 152; SKU @**108** | differs -> #1; read from ntf v6 on (#2) |
| INIT_COMPLETE_NOTIF (0, 0x04) | – | no struct (a notification the wait matches by id) | waited by id | same |
| INIT_EXTENDED_CFG (2, 0x03) | – | `iwl_init_extended_cfg_cmd` alive.h: 4 B, init_flags 0; enum: DEBUG_CFG 0, NVM 1, PHY 2 | 4 B; sent PHY(4) alone | size same; value differs -> #3 |
| PHY_CONFIGURATION (1, 0x6a) | 3 | `iwl_phy_cfg_cmd_v3` config.h: 28 B; phy_cfg 0, calib_control 4 (flow 4, event 8), phy_specific_cfg 12 | 28; 0/4/8, rest zero | same |
| SOC_CONFIGURATION (2, 0x01) | 2 | `iwl_soc_configuration_cmd` system.h: 8 B; flags 0 (DISCRETE BIT0, LOW_LATENCY BIT1), latency 4 | 8; 3, 12000 | same |
| POWER_TABLE (1, 0x77) | 7 | `iwl_device_power_cmd` power.h: 4 B; flags 0 (POWER_SAVE_ENA BIT0) | 4; 0 | same; value: decision D1 |
| BT_CONFIG (1, 0x9b) | 6 | `iwl_bt_coex_cmd` coex.h VER_6: 8 B; mode 0, enabled_modules 4 | 8; NW=1, BIT0\|BIT4 (MPLUT declared, capa 67) | same (mvm/coex.c:159-171) |
| SCAN_CFG (1, 0x0c) | 5 | `iwl_scan_config` scan.h VER_5: 12 B; cam 0, promisc 1, bcast_sta_id 2, tx_chains 4, rx_chains 8 | 12; 0,0,0,0, tx, rx | same |
| SCAN_REQ_UMAC (1, 0x0d) | 18 | `iwl_scan_req_umac_v18` scan.h: 1948 B; uid 0, ooc 4, general 8 (36 B: flags 8, start_link 11, dwell 12, adwell 14/15/16, budget 18, prio 36, passive 40), channel_params 44 (flags, count, n_aps, 68 x 8 from 48, band in flags bits 30-31), periodic 592, probe 604 (mac_header 604, band_data 608, common 620, buf 624, direct_scan 1140 of 34) | 1948; every offset equal | same |
| MAC_CONFIG (3, 0x08) | 4 | `iwl_mac_config_cmd` mac-cfg.h VER_4: 56 B; id_and_color 0, action 4, mac_type 8, local_mld_addr 12, filter_flags 20, wifi_gen 24, nic_not_ack 32, client 36 (is_assoc 36, assoc_id 40) | 56; equal; BSS_STA 5 | same |
| LINK_CONFIG (3, 0x09) | 9 | `iwl_link_config_cmd` mac-cfg.h, sent whole by the reference (mvm/link.c:16) whatever the version: 208 B; action 0, link_id 4, mac_id 8, phy_id 12, addr 16, modify_mask 24, active 28, cck 36, ofdm 40, preamble 44, slot 48, protection 52, qos 56, ac[5] 60, txf[4] 104, bi 136, dtim 140, flags 148, spec_link_id 166 | 208; every offset equal; modify bits BIT0-4 equal | same |
| STA_CONFIG (3, 0x0a) | 3 | `iwl_sta_cfg_cmd` mac-cfg.h VER_3: 112 B; sta_id 0, link_mask 4, peer_mld 8, peer_link 16, station_type 24, assoc_id 28, mfp 36; STATION_TYPE_PEER 0 | 112; equal | same |
| STA_REMOVE (3, 0x0c) | – | `iwl_remove_sta_cmd`: 4 B, sta_id 0 | 4 | same |
| PHY_CONTEXT (1, 0x08) | 6 | `iwl_phy_context_cmd` phy-ctxt.h VER_6: 32 B; id_and_color 0, action 4, ci 8 (channel as a word 8, band 12, width 13, ctrl_pos 14), lmac_id 16, sbb 20, dsp 24, secondary_ctrl 28 | 32; equal | same |
| SESSION_PROTECTION (3, 0x05) | 2 | `iwl_session_prot_cmd` time-event.h VER_2: 24 B; id_and_color 0, action 4, conf_id 8 (ASSOC 0), duration 12 | 24; equal | same |
| SESSION_PROTECTION_NOTIF (3, 0xfb) | 99/3 | `iwl_session_prot_notif`: 16 B | ignored | same (nothing parsed) |
| MISSED_BEACONS_NOTIF (3, 0xf6) | 99/5 | `iwl_missed_beacons_notif` VER_5: 20 B | a log line only | same |
| SCD_QUEUE_CONFIG (5, 0x17) | 3/2 | `iwl_scd_queue_cfg_cmd` datapath.h VER_3: 36 B; operation 0, add.sta_mask 4, tid 8, flags 12 (the reference passes 0: mvm/sta.c:884, pcie/tx-gen2.c:1085), cb_size 16, bc_dram_addr 20, tfdq_dram_addr 28; response `iwl_tx_queue_cfg_rsp` txq.h VER_2: 8 B, queue_number 0, write_pointer 4 | 36; equal, flags 0; response 8: id 0, write 4 | same |
| TX_ANT_CONFIGURATION (1, 0x98) | 1 | `iwl_tx_ant_cfg_cmd` config.h: 4 B | 4 | same |
| MCC_UPDATE (1, 0xc8) | 1/10 | cmd `iwl_mcc_update_cmd` nvm-reg.h: 28 B, sent whole by the reference; resp header by ntf version: v3 16, v4 20, v8 24 (n_channels the last word) | 28; header 24 only | cmd same; resp header by version -> #2 |
| PNVM_INIT_COMPLETE (12, 0xfe) | 99/1 | `iwl_pnvm_init_complete_ntfy`: 4 B | waited by id | same |
| NVM_ACCESS (1, 0x88) | 3/3 | `iwl_nvm_access_cmd` nvm-reg.h: 8 B + data (op_code, target, type, offset, length) | not sent | decision D3 |
| NVM_ACCESS_COMPLETE (12, 0x00) | 1 | `iwl_nvm_access_complete_cmd`: 4 B reserved | not sent | missing -> #3 |
| ADD_STA_KEY / REMOVE_STA_KEY | – | `fw/api/sta.h` | not sent: crypto is in software (rx.c) | n/a |
| TX_CMD (0, 0x1c) | 12/9 | `iwl_tx_cmd` tx.h VER_12 after the 4-byte header: 28 B; len 0, flags 2 (enum iwl_tx_cmd_flags: CMD_RATE BIT0, ENCRYPT_DIS BIT1), offload_assist 4 (MH_SIZE 8, PAD 13), dram_info 8, rate_n_flags 16, timestamp 20, reserved 24; response `iwl_tx_resp` VER_9: frame_count 0, tx_queue 36, status 40 (SUCCESS 0x01), the SSN one entry past frame_count (mvm/tx.c iwl_mvm_get_scd_ssn) | 28; equal; resp 0/36/40, SSN at 40+4*count | same |
| REPLY_RX_MPDU_CMD (0, 0xc1) | 99/10 | `iwl_rx_mpdu_desc` rx.h, the same layout VER_3..10: 64 B; mpdu_len 0, mac_flags1 2 (MIC_CRC 0xf0), mac_flags2 3 (PAD 0x20), mac_phy_band 7 (BAND_MASK 0xc0), status 12 (CRC_OK BIT0, OVERRUN_OK BIT1), v3 part 20: energy_a 40, energy_b 41, channel 42 | 64; equal | same |
| SCAN_ITERATION_COMPLETE_UMAC (0, 0xb5) | 99/3 | `iwl_umac_scan_iter_complete_notif` VER_3: 924 B | ignored | same |
| SCAN_COMPLETE_UMAC (0, 0x0f) | 99/1 | `iwl_umac_scan_complete` VER_1: 16 B; status 6 | status @6 | same |
| command header | – | `iwl_cmd_header_wide` cmdhdr.h: 8 B; cmd 0, group 1, sequence 2, length 4, reserved 6, version 7; a legacy command's group byte is 1 (iwl-trans.c:322-325) | 8 B equal, but group 0 for legacy commands | differs -> #4 |

## Part 2: the sequence after ALIVE, side by side

Reference for a client station on this device (unified image, non-AP, discrete, no SISO
diversity): `iwl_mvm_up` -> `iwl_mvm_load_rt_fw` -> `iwl_run_unified_mvm_ucode`.

| Step | Reference (file:line) | Ours (before -> after) | Verdict |
|---|---|---|---|
| alive wait | `iwl_mvm_load_ucode_wait_alive` (mvm/fw.c:286-450): UCODE_ALIVE_NTFY, sku_id copied from v6 on (:126-133); then the WFPM prints for AX210+ (:331-342) | `IwlWaitAlive`, same; sku at 108 -> 116 (#1); WFPM line labels -> #6 | fixed |
| PNVM | `iwl_pnvm_load` (fw/pnvm.c) by sku_id, doorbell UREG_DOORBELL_TO_ISR6 PNVM bit, wait PNVM_INIT_COMPLETE | `IwlLoadPnvm`, same; never matched before #1 | fixed by #1 |
| init flags | `INIT_EXTENDED_CFG_CMD` init_flags = `BIT(IWL_INIT_NVM)` (:602-610, PHY only with siso diversity) | PHY alone -> NVM (#3) | fixed |
| NVM access done | `NVM_ACCESS_COMPLETE` = {} (:674-681) | absent -> sent (#3) | fixed |
| PHY cfg | `iwl_send_phy_cfg_cmd` (:553-596): v3 28 B, phy_cfg from the TLV with the antenna fields of the NVM if read (none yet), calib triggers from DEF_CALIB | same bytes (TLV, DEF_CALIB), v3 size | same |
| init wait | INIT_COMPLETE_NOTIF | same | same |
| NVM read | `iwl_get_nvm` (mvm/nvm.c): NVM_ACCESS_CMD reads SW, PHY_SKU, REGULATORY, CALIBRATION...; from them the MAC address, bands, LAR, antennas | not read: MAC from CSR, channels from the MCC response, antennas from the TLV | decision D3 |
| TX ant | `iwl_send_tx_ant_cfg(iwl_mvm_get_valid_tx_ant)` | `TX_ANT_CONFIGURATION`, TLV chains | same |
| BT | `iwl_mvm_send_bt_init_conf`: NW, MPLUT (capa 67 declared), HIGH_BAND_RET | same | same |
| soc latency | `iwl_set_soc_latency` (fw/init.c:58-112): DISCRETE (not integrated), LOW_LATENCY (SCAN_REQ v18 >= 2, low_latency_xtal), latency 12000 (cfg/bz.c:88) | same | same |
| lari, rxq, rss, sf, dbg, dqa | sent by the reference (mvm/fw.c:1797-1830); none needed for one receive queue and one command queue; not sent | not sent | n/a (one rx queue) |
| power | `iwl_mvm_power_update_device`: DEVICE_POWER_FLAGS_POWER_SAVE_ENA unless CAM (mvm/power.c:490-491) | 0 (no power save) | decision D1 |
| MCC | `iwl_mvm_init_mcc` -> `iwl_mvm_update_mcc("ZZ", OLD_FW)` (:416-470): 28 B, response header by version | same bytes, header now by version (#2) | same |
| scan cfg | `iwl_mvm_config_scan` (mvm/scan.c:1248-1278): v5, bcast_sta_id 0, valid tx/rx chains | same, now last of the three (#5) | fixed |
| aux sta, tt, ctdp, ltr, recovery, ptp, ppag, sar, sgom, tas, leds, uats, rfi | reference only (BIOS/ACPI tables, thermal, localization); not needed to associate | not sent | n/a |
| MAC, LINK, PHY, STA, queues, session protection | `iwl_mvm_add_link`, `iwl_mvm_mld_add_mac`, `iwl_mvm_phy_ctxt_add`, `iwl_mvm_sta_cfg`, `iwl_mvm_sta_alloc_queue`, `iwl_mvm_schedule_session_protection` | same commands, sizes and offsets (Part 1) | same; values D2 |

## Decisions for Megan (not done: the reference does not prove them without the device)

- **D1 POWER_TABLE value**: the reference enables power save (flags BIT0) unless its scheme is CAM;
  ours sends 0. Both are legal values of `iwl_device_power_cmd`; the driver's choice is CAM.
  Default: keep 0 (no firmware power save until the association path is seen to work).
- **D2 link and station values**: the session-protection duration (ours 900 TU; the reference's
  is `MSEC_TO_TU(duration)` of its association timeout, mvm/time-event.c:1132), the EDCA defaults,
  the 0x15 OFDM basic-rate mask and `MFP=1` before association are the driver's own values, not
  the reference's. Default: leave until the first association attempt logs the firmware's answers.
- **D3 NVM read**: the reference reads the NVM sections through NVM_ACCESS_CMD (v3) after
  INIT_COMPLETE; ours never does, so LAR, bands and antennas come from the MCC response and the
  PHY TLV. Default: leave; add if the firmware rejects an MCC or antenna value.

## Not done / limits

- No device run: none of the six changes is observed on the hardware. The refusal in
  `IwlSendCommand` is compile-verified only (its branch compares values the host tests pin).
- The reference's `iwl_get_nvm`, `iwl_mvm_lari_cfg`, RSS/RFH queue configuration and the
  BIOS-table commands are not ported; none is on the path to an association on a one-queue
  configuration.
- The MCC response's `cap`, `time`, `geo_info` fields and the RX descriptor's `phy_info`,
  `rate_n_flags` are not read by the driver and were not compared beyond their offsets.

## Gates (per commit and on the tip)

| Commit | iwlbe.sys from source | ctest -R "iwlbe\.\|ndis\." | cppcheck | mutation rows |
|---|---|---|---|---|
| c4c4b3a98f3 | 8 compile steps, 1 link, 0 warnings | 12/12 | 0 (ucode.c) | n/a (constant); the test fails to compile at 108 |
| 949990898c6 | 8, 1, 0 | 12/12 | 0 (fwparse.c, trans.c, ucode.c) | 7/7 killed (`logs/mutations-cmdver.txt`) |
| 1af69a2dd5f | 8, 1, 0 | 12/12 | 0 (ucode.c, trans.c) | n/a (no new parsing logic) |
| ebcee8d889c | 8, 1, 0 | 12/12 | 0 (trans.c) | n/a (one-line mapping, pinned) |
| c1d71835cc3 | 8, 1, 0 | 12/12 | 0 (ucode.c) | n/a (order only) |
| 079bbab4002 | 8, 1, 0 | 12/12 | 0 (trans.c) | n/a (labels only) |
| tip 079bbab4002 | 8, 1, 0 warnings, 409600 bytes | 12/12 | 0 (fwparse.c, trans.c, ucode.c) | – |

Logs under `logs/` (build-wifi7-*.log, ctest-wifi7-*.txt, cppcheck-wifi7-final-*.txt,
mutations-cmdver.txt, reference-struct-sizes.txt); scripts under `tools-used/` (the two gate
scripts as used, run-host-tests.sh, cmdver-mutations.sh, decode.py, sizecmd.c with its shim and
mirror script).
