/* WIFI-7: sizes and offsets of the reference command and notification structures, as the
 * compiler computes them from the reference headers themselves (included unchanged through the
 * symlinked mirror; nothing copied). Host-only verification aid, never enters the tree. */
#include <stdio.h>
#include <stddef.h>
#include <linux/types.h>
#include <linux/bits.h>
#include <linux/bitops.h>
#include "fw/api/alive.h"
#include "fw/api/cmdhdr.h"
#include "fw/api/config.h"
#include "fw/api/system.h"
#include "fw/api/coex.h"
#include "fw/api/phy-ctxt.h"
#include "fw/api/mac-cfg.h"
#include "fw/api/mac.h"
#include "fw/api/time-event.h"
#include "fw/api/datapath.h"
#include "fw/api/nvm-reg.h"
#include "fw/api/power.h"
#include "fw/api/scan.h"
#include "fw/api/tx.h"
#include "fw/api/rx.h"
#include "fw/api/commands.h"
#include "fw/file.h"

#define S(t) printf("sizeof %-40s = %3zu\n", #t, sizeof(struct t))
#define O(t, f) printf("  %-36s %-48s @%3zu (size %zu)\n", #t, #f, offsetof(struct t, f), sizeof(((struct t *)0)->f))

int main(void)
{
    puts("== cmd header");
    S(iwl_cmd_header); O(iwl_cmd_header, cmd); O(iwl_cmd_header, group_id); O(iwl_cmd_header, sequence);
    S(iwl_cmd_header_wide); O(iwl_cmd_header_wide, cmd); O(iwl_cmd_header_wide, group_id); O(iwl_cmd_header_wide, sequence);
    O(iwl_cmd_header_wide, length); O(iwl_cmd_header_wide, reserved); O(iwl_cmd_header_wide, version);
    S(iwl_cmd_response); O(iwl_cmd_response, status);
    S(iwl_fw_cmd_version); O(iwl_fw_cmd_version, cmd); O(iwl_fw_cmd_version, group); O(iwl_fw_cmd_version, cmd_ver); O(iwl_fw_cmd_version, notif_ver);
    printf("IWL_FW_CMD_VER_UNKNOWN=%d IWL_UCODE_TLV_CMD_VERSIONS=%d\n", IWL_FW_CMD_VER_UNKNOWN, IWL_UCODE_TLV_CMD_VERSIONS);
    puts("== alive (v8)");
    S(iwl_alive_ntf); O(iwl_alive_ntf, status); O(iwl_alive_ntf, flags); O(iwl_alive_ntf, lmac_data); O(iwl_alive_ntf, lmac_data[1]);
    O(iwl_alive_ntf, umac_data); O(iwl_alive_ntf, sku_id); O(iwl_alive_ntf, sku_id.data); O(iwl_alive_ntf, imr); O(iwl_alive_ntf, platform_id);
    S(iwl_lmac_alive); O(iwl_lmac_alive, ucode_major); O(iwl_lmac_alive, ucode_minor); O(iwl_lmac_alive, ver_subtype); O(iwl_lmac_alive, ver_type);
    O(iwl_lmac_alive, mac); O(iwl_lmac_alive, opt); O(iwl_lmac_alive, timestamp); O(iwl_lmac_alive, dbg_ptrs);
    O(iwl_lmac_alive, dbg_ptrs.error_event_table_ptr); O(iwl_lmac_alive, dbg_ptrs.scd_base_ptr);
    S(iwl_umac_alive); O(iwl_umac_alive, umac_major); O(iwl_umac_alive, umac_minor); O(iwl_umac_alive, dbg_ptrs.error_info_addr); O(iwl_umac_alive, dbg_ptrs.dbg_print_buff_addr);
    puts("== init extended cfg / phy cfg / soc / bt / tx ant");
    S(iwl_init_extended_cfg_cmd); O(iwl_init_extended_cfg_cmd, init_flags);
    S(iwl_phy_cfg_cmd_v3); O(iwl_phy_cfg_cmd_v3, phy_cfg); O(iwl_phy_cfg_cmd_v3, calib_control); O(iwl_phy_cfg_cmd_v3, calib_control.flow_trigger); O(iwl_phy_cfg_cmd_v3, calib_control.event_trigger); O(iwl_phy_cfg_cmd_v3, phy_specific_cfg); O(iwl_phy_cfg_cmd_v3, phy_specific_cfg.filter_cfg_chains);
    S(iwl_phy_cfg_cmd_v1);
    S(iwl_soc_configuration_cmd); O(iwl_soc_configuration_cmd, flags); O(iwl_soc_configuration_cmd, latency);
    S(iwl_bt_coex_cmd); O(iwl_bt_coex_cmd, mode); O(iwl_bt_coex_cmd, enabled_modules);
    S(iwl_tx_ant_cfg_cmd); O(iwl_tx_ant_cfg_cmd, valid);
    puts("== power table");
    S(iwl_device_power_cmd); O(iwl_device_power_cmd, flags); O(iwl_device_power_cmd, reserved);
    S(iwl_powertable_cmd);
    puts("== scan config");
    S(iwl_scan_config); O(iwl_scan_config, enable_cam_mode); O(iwl_scan_config, enable_promiscouos_mode); O(iwl_scan_config, bcast_sta_id); O(iwl_scan_config, reserved); O(iwl_scan_config, tx_chains); O(iwl_scan_config, rx_chains);
    puts("== nvm / mcc");
    S(iwl_nvm_access_complete_cmd);
    S(iwl_nvm_access_cmd); O(iwl_nvm_access_cmd, op_code); O(iwl_nvm_access_cmd, target); O(iwl_nvm_access_cmd, type); O(iwl_nvm_access_cmd, offset); O(iwl_nvm_access_cmd, length); S(iwl_nvm_access_resp); O(iwl_nvm_access_resp, offset); O(iwl_nvm_access_resp, length); O(iwl_nvm_access_resp, type); O(iwl_nvm_access_resp, status);
    S(iwl_mcc_update_cmd); O(iwl_mcc_update_cmd, mcc); O(iwl_mcc_update_cmd, source_id); O(iwl_mcc_update_cmd, reserved); O(iwl_mcc_update_cmd, key); O(iwl_mcc_update_cmd, reserved2);
    S(iwl_mcc_update_resp_v8); O(iwl_mcc_update_resp_v8, status); O(iwl_mcc_update_resp_v8, mcc); O(iwl_mcc_update_resp_v8, padding); O(iwl_mcc_update_resp_v8, cap); O(iwl_mcc_update_resp_v8, time); O(iwl_mcc_update_resp_v8, geo_info); O(iwl_mcc_update_resp_v8, source_id); O(iwl_mcc_update_resp_v8, reserved); O(iwl_mcc_update_resp_v8, n_channels);
    S(iwl_pnvm_init_complete_ntfy);
    puts("== mac conf");
    S(iwl_mac_config_cmd); O(iwl_mac_config_cmd, id_and_color); O(iwl_mac_config_cmd, action); O(iwl_mac_config_cmd, mac_type); O(iwl_mac_config_cmd, local_mld_addr); O(iwl_mac_config_cmd, reserved_for_local_mld_addr); O(iwl_mac_config_cmd, filter_flags);
    O(iwl_mac_config_cmd, wifi_gen); O(iwl_mac_config_cmd, nic_not_ack_enabled); O(iwl_mac_config_cmd, client); O(iwl_mac_config_cmd, client.is_assoc); O(iwl_mac_config_cmd, client.assoc_id); O(iwl_mac_config_cmd, client.ctwin);
    S(iwl_mac_client_data); S(iwl_mac_wifi_gen_support); S(iwl_mac_wifi_gen_support_v2);
    S(iwl_link_config_cmd); O(iwl_link_config_cmd, action); O(iwl_link_config_cmd, link_id); O(iwl_link_config_cmd, mac_id); O(iwl_link_config_cmd, phy_id); O(iwl_link_config_cmd, local_link_addr); O(iwl_link_config_cmd, modify_mask); O(iwl_link_config_cmd, active);
    O(iwl_link_config_cmd, cck_rates); O(iwl_link_config_cmd, ofdm_rates); O(iwl_link_config_cmd, cck_short_preamble); O(iwl_link_config_cmd, short_slot); O(iwl_link_config_cmd, protection_flags); O(iwl_link_config_cmd, qos_flags);
    O(iwl_link_config_cmd, ac); O(iwl_link_config_cmd, ac[1]); O(iwl_link_config_cmd, ac[4]); O(iwl_link_config_cmd, htc_trig_based_pkt_ext); O(iwl_link_config_cmd, trig_based_txf); O(iwl_link_config_cmd, bi); O(iwl_link_config_cmd, dtim_interval);
    O(iwl_link_config_cmd, puncture_mask); O(iwl_link_config_cmd, frame_time_rts_th); O(iwl_link_config_cmd, flags); O(iwl_link_config_cmd, flags_mask); O(iwl_link_config_cmd, max_bssid_indicator); O(iwl_link_config_cmd, ref_bssid_addr); O(iwl_link_config_cmd, bssid_index); O(iwl_link_config_cmd, bss_color); O(iwl_link_config_cmd, spec_link_id); O(iwl_link_config_cmd, ibss_bssid_addr); O(iwl_link_config_cmd, npca_params); O(iwl_link_config_cmd, prio_edca_params); O(iwl_link_config_cmd, reserved3);
    S(iwl_ac_qos); S(iwl_he_backoff_conf); S(iwl_he_pkt_ext_v2);
    S(iwl_sta_cfg_cmd); O(iwl_sta_cfg_cmd, sta_id); O(iwl_sta_cfg_cmd, link_mask); O(iwl_sta_cfg_cmd, peer_mld_address); O(iwl_sta_cfg_cmd, peer_link_address); O(iwl_sta_cfg_cmd, station_type); O(iwl_sta_cfg_cmd, assoc_id); O(iwl_sta_cfg_cmd, beamform_flags); O(iwl_sta_cfg_cmd, mfp); O(iwl_sta_cfg_cmd, mimo); O(iwl_sta_cfg_cmd, mimo_protection); O(iwl_sta_cfg_cmd, ack_enabled); O(iwl_sta_cfg_cmd, tx_ampdu_spacing); O(iwl_sta_cfg_cmd, tx_ampdu_max_size); O(iwl_sta_cfg_cmd, sp_length); O(iwl_sta_cfg_cmd, uapsd_acs); O(iwl_sta_cfg_cmd, pkt_ext); O(iwl_sta_cfg_cmd, htc_flags);
    S(iwl_remove_sta_cmd); O(iwl_remove_sta_cmd, sta_id);
    S(iwl_missed_beacons_notif); O(iwl_missed_beacons_notif, link_id); O(iwl_missed_beacons_notif, consec_missed_beacons_since_last_rx); O(iwl_missed_beacons_notif, consec_missed_beacons); O(iwl_missed_beacons_notif, other_link_id); O(iwl_missed_beacons_notif, consec_missed_beacons_other_link);
    puts("== session protection");
    S(iwl_session_prot_cmd); O(iwl_session_prot_cmd, id_and_color); O(iwl_session_prot_cmd, action); O(iwl_session_prot_cmd, conf_id); O(iwl_session_prot_cmd, duration_tu); O(iwl_session_prot_cmd, repetition_count); O(iwl_session_prot_cmd, interval);
    S(iwl_session_prot_notif); O(iwl_session_prot_notif, mac_link_id); O(iwl_session_prot_notif, status); O(iwl_session_prot_notif, start); O(iwl_session_prot_notif, conf_id);
    puts("== phy context");
    S(iwl_fw_channel_info); S(iwl_fw_channel_info_v1);
    S(iwl_phy_context_cmd); O(iwl_phy_context_cmd, id_and_color); O(iwl_phy_context_cmd, action); O(iwl_phy_context_cmd, ci); O(iwl_phy_context_cmd, ci.band); O(iwl_phy_context_cmd, ci.channel); O(iwl_phy_context_cmd, ci.ctrl_pos); O(iwl_phy_context_cmd, ci.reserved); O(iwl_phy_context_cmd, lmac_id); O(iwl_phy_context_cmd, ci.width); O(iwl_phy_context_cmd, lmac_id); O(iwl_phy_context_cmd, rxchain_info); O(iwl_phy_context_cmd, sbb_bandwidth); O(iwl_phy_context_cmd, dsp_cfg_flags); O(iwl_phy_context_cmd, secondary_ctrl_chnl_loc); O(iwl_phy_context_cmd, reserved);
    puts("== scd queue");
    S(iwl_scd_queue_cfg_cmd); O(iwl_scd_queue_cfg_cmd, operation); O(iwl_scd_queue_cfg_cmd, u); O(iwl_scd_queue_cfg_cmd, u.add.sta_mask); O(iwl_scd_queue_cfg_cmd, u.add.tid); O(iwl_scd_queue_cfg_cmd, u.add.flags); O(iwl_scd_queue_cfg_cmd, u.add.cb_size); O(iwl_scd_queue_cfg_cmd, u.add.bc_dram_addr); O(iwl_scd_queue_cfg_cmd, u.add.tfdq_dram_addr); O(iwl_scd_queue_cfg_cmd, u.remove.sta_mask); O(iwl_scd_queue_cfg_cmd, u.remove.tid);
    puts("== tx / rx");
    S(iwl_tx_cmd); O(iwl_tx_cmd, len); O(iwl_tx_cmd, flags); O(iwl_tx_cmd, offload_assist); O(iwl_tx_cmd, dram_info); O(iwl_tx_cmd, rate_n_flags); O(iwl_tx_cmd, driver_timestamp); O(iwl_tx_cmd, reserved); 
    S(iwl_rx_mpdu_desc); O(iwl_rx_mpdu_desc, mpdu_len); O(iwl_rx_mpdu_desc, mac_flags1); O(iwl_rx_mpdu_desc, mac_flags2); O(iwl_rx_mpdu_desc, amsdu_info); O(iwl_rx_mpdu_desc, phy_info); O(iwl_rx_mpdu_desc, mac_phy_band); O(iwl_rx_mpdu_desc, status); O(iwl_rx_mpdu_desc, reorder_data); O(iwl_rx_mpdu_desc, v3);
    S(iwl_rx_mpdu_desc_v3);
    puts("== scan req / notifs");
    S(iwl_umac_scan_complete); O(iwl_umac_scan_complete, uid); O(iwl_umac_scan_complete, last_schedule); O(iwl_umac_scan_complete, last_iter); O(iwl_umac_scan_complete, status); O(iwl_umac_scan_complete, ebs_status);
    S(iwl_umac_scan_iter_complete_notif); O(iwl_umac_scan_iter_complete_notif, uid); O(iwl_umac_scan_iter_complete_notif, scanned_channels); O(iwl_umac_scan_iter_complete_notif, status); O(iwl_umac_scan_iter_complete_notif, last_channel);
    S(iwl_scan_req_umac); S(iwl_scan_req_umac_v12); S(iwl_scan_req_umac_v17); S(iwl_scan_req_umac_v18);
    S(iwl_scan_general_params_v11); O(iwl_scan_general_params_v11, flags); O(iwl_scan_general_params_v11, reserved); O(iwl_scan_general_params_v11, scan_start_mac_or_link_id); O(iwl_scan_general_params_v11, active_dwell); O(iwl_scan_general_params_v11, adwell_default_2g); O(iwl_scan_general_params_v11, adwell_default_5g); O(iwl_scan_general_params_v11, adwell_default_social_chn); O(iwl_scan_general_params_v11, flags2); O(iwl_scan_general_params_v11, adwell_max_budget); O(iwl_scan_general_params_v11, max_out_of_time); O(iwl_scan_general_params_v11, suspend_time); O(iwl_scan_general_params_v11, scan_priority); O(iwl_scan_general_params_v11, passive_dwell); O(iwl_scan_general_params_v11, num_of_fragments);
    S(iwl_scan_channel_params_v8); O(iwl_scan_channel_params_v8, flags); O(iwl_scan_channel_params_v8, count); O(iwl_scan_channel_params_v8, n_aps_override); O(iwl_scan_channel_params_v8, channel_config); S(iwl_scan_channel_cfg_umac);
    printf("SCAN_MAX_NUM_CHANS_V3=%d SCAN_MAX_NUM_CHANS_V4=%d IWL_MAX_SCHED_SCAN_PLANS=%d AC_NUM=%d MAX_HE_SUPP_NSS=%d MAX_CHANNEL_BW_INDX_API_D_VER_2=%d SCAN_SHORT_SSID_MAX_SIZE=%d SCAN_BSSID_MAX_SIZE=%d PROBE_OPTION_MAX=%d\n", SCAN_MAX_NUM_CHANS_V3, SCAN_MAX_NUM_CHANS_V4, IWL_MAX_SCHED_SCAN_PLANS, AC_NUM, MAX_HE_SUPP_NSS, MAX_CHANNEL_BW_INDX_API_D_VER_2, SCAN_SHORT_SSID_MAX_SIZE, SCAN_BSSID_MAX_SIZE, PROBE_OPTION_MAX);
    S(iwl_scan_periodic_parms_v1); O(iwl_scan_periodic_parms_v1, schedule); O(iwl_scan_periodic_parms_v1, delay); S(iwl_scan_umac_schedule); S(iwl_scan_probe_params_v4); S(iwl_scan_probe_req); O(iwl_scan_probe_params_v4, preq); O(iwl_scan_probe_params_v4, preq.mac_header); O(iwl_scan_probe_params_v4, preq.band_data); O(iwl_scan_probe_params_v4, preq.common_data); O(iwl_scan_probe_params_v4, preq.buf); O(iwl_scan_probe_params_v4, short_ssid_num); O(iwl_scan_probe_params_v4, bssid_num); O(iwl_scan_probe_params_v4, direct_scan); O(iwl_scan_probe_params_v4, short_ssid); O(iwl_scan_probe_params_v4, bssid_array); S(iwl_scan_probe_segment); S(iwl_ssid_ie); S(iwl_scan_req_params_v18); O(iwl_scan_req_umac_v18, scan_params); O(iwl_scan_req_umac_v18, scan_params.general_params); O(iwl_scan_req_umac_v18, scan_params.channel_params); O(iwl_scan_req_umac_v18, scan_params.periodic_params); O(iwl_scan_req_umac_v18, scan_params.probe_params); O(iwl_scan_req_umac_v18, scan_params.probe_params.preq.buf);
    puts("== commands.h ids");
    printf("groups: LEGACY=%d LONG=%d SYSTEM=%d MAC_CONF=%d DATA_PATH=%d SCAN=%d BT_COEX=%d REGULATORY_AND_NVM=%d DEBUG=%d\n", LEGACY_GROUP, LONG_GROUP, SYSTEM_GROUP, MAC_CONF_GROUP, DATA_PATH_GROUP, SCAN_GROUP, BT_COEX_GROUP, REGULATORY_AND_NVM_GROUP, DEBUG_GROUP);
    printf("legacy: UCODE_ALIVE_NTFY=0x%x INIT_COMPLETE_NOTIF=0x%x PHY_CONTEXT_CMD=0x%x SCAN_COMPLETE_UMAC=0x%x TX_CMD=0x%x PHY_CONFIGURATION_CMD=0x%x POWER_TABLE_CMD=0x%x TX_ANT_CONFIGURATION_CMD=0x%x BT_CONFIG=0x%x SCAN_ITERATION_COMPLETE_UMAC=0x%x REPLY_RX_MPDU_CMD=0x%x MCC_UPDATE_CMD=0x%x ADD_STA_KEY=0x%x REMOVE_STA_KEY=0x%x\n",
        UCODE_ALIVE_NTFY, INIT_COMPLETE_NOTIF, PHY_CONTEXT_CMD, SCAN_COMPLETE_UMAC, TX_CMD, PHY_CONFIGURATION_CMD, POWER_TABLE_CMD, TX_ANT_CONFIGURATION_CMD, BT_CONFIG, SCAN_ITERATION_COMPLETE_UMAC, REPLY_RX_MPDU_CMD, MCC_UPDATE_CMD, ADD_STA_KEY, REMOVE_STA);
    printf("long: SCAN_CFG_CMD=0x%x SCAN_REQ_UMAC=0x%x NVM_ACCESS_CMD=0x%x\n", SCAN_CFG_CMD, SCAN_REQ_UMAC, NVM_ACCESS_CMD);
    printf("system: SOC_CONFIGURATION_CMD=0x%x INIT_EXTENDED_CFG_CMD=0x%x\n", SOC_CONFIGURATION_CMD, INIT_EXTENDED_CFG_CMD);
    printf("mac_conf: SESSION_PROTECTION_CMD=0x%x MAC_CONFIG_CMD=0x%x LINK_CONFIG_CMD=0x%x STA_CONFIG_CMD=0x%x STA_REMOVE_CMD=0x%x MISSED_BEACONS_NOTIF=0x%x SESSION_PROTECTION_NOTIF=0x%x\n", SESSION_PROTECTION_CMD, MAC_CONFIG_CMD, LINK_CONFIG_CMD, STA_CONFIG_CMD, STA_REMOVE_CMD, MISSED_BEACONS_NOTIF, SESSION_PROTECTION_NOTIF);
    printf("data_path: SCD_QUEUE_CONFIG_CMD=0x%x SCD_QUEUE_CONFIG =0x%x\n", SCD_QUEUE_CONFIG_CMD, SCD_QUEUE_CFG);
    printf("regulatory: NVM_ACCESS_COMPLETE=0x%x PNVM_INIT_COMPLETE_NTFY=0x%x\n", NVM_ACCESS_COMPLETE, PNVM_INIT_COMPLETE_NTFY);
    return 0;
}
