#!/usr/bin/env python3
"""WIFI-7: independent decode of TLV 30 (capabilities) and TLV 48 (command versions) of the shipped
firmware file; read-only."""
import struct, sys
FW = "<home>/Projects/LiberNT/drivers/network/dd/iwlbe/fw/iwlwifi-gl-c0-fm-c0-c109.ucode"
data = open(FW, "rb").read()
off = 88
caps = {}
ver = {}
while len(data) - off >= 8:
    t, l = struct.unpack_from("<II", data, off); off += 8
    if t == 30 and l >= 8:
        caps[struct.unpack_from("<I", data, off)[0]] = struct.unpack_from("<I", data, off + 4)[0]
    if t == 48:
        n = l // 4
        for i in range(n):
            c, g, cv, nv = struct.unpack_from("<BBBB", data, off + 4 * i)
            ver[(g, c)] = (cv, nv)
    off += (l + 3) & ~3
print("file bytes", len(data), "cmd-version entries", len(ver))
def capa(n): return bool(caps.get(n // 32, 0) & (1 << (n % 32)))
for name, n in [("LAR_SUPPORT", 1), ("UMAC_SCAN", 2), ("SOC_LATENCY_SUPPORT", 37), ("BT_MPLUT_SUPPORT", 67), ("LAR_SUPPORT_V3", 73)]:
    print("capa %-20s (%2d): capa[%d] bit %d = %s" % (name, n, n // 32, n % 32, capa(n)))
print("capa words:", {k: "0x%08x" % v for k, v in sorted(caps.items())})
rows = [("LEGACY", 0, 1, "UCODE_ALIVE_NTFY"), ("LEGACY", 0, 0x04, "INIT_COMPLETE_NOTIF"), ("LEGACY", 0, 0x08, "PHY_CONTEXT_CMD"), ("LEGACY", 0, 0x0f, "SCAN_COMPLETE_UMAC"),
        ("LEGACY", 0, 0x1c, "TX_CMD"), ("LEGACY", 0, 0x6a, "PHY_CONFIGURATION_CMD"), ("LEGACY", 0, 0x77, "POWER_TABLE_CMD"), ("LEGACY", 0, 0x98, "TX_ANT_CONFIGURATION_CMD"),
        ("LEGACY", 0, 0x9b, "BT_CONFIG"), ("LEGACY", 0, 0xb5, "SCAN_ITERATION_COMPLETE_UMAC"), ("LEGACY", 0, 0xc1, "REPLY_RX_MPDU_CMD"), ("LEGACY", 0, 0xc8, "MCC_UPDATE_CMD"),
        ("LONG", 1, 0x0c, "SCAN_CFG_CMD"), ("LONG", 1, 0x0d, "SCAN_REQ_UMAC"), ("LONG", 1, 0x88, "NVM_ACCESS_CMD"),
        ("SYSTEM", 2, 0x01, "SOC_CONFIGURATION_CMD"), ("SYSTEM", 2, 0x03, "INIT_EXTENDED_CFG_CMD"),
        ("MAC_CONF", 3, 0x05, "SESSION_PROTECTION_CMD"), ("MAC_CONF", 3, 0x08, "MAC_CONFIG_CMD"), ("MAC_CONF", 3, 0x09, "LINK_CONFIG_CMD"), ("MAC_CONF", 3, 0x0a, "STA_CONFIG_CMD"),
        ("MAC_CONF", 3, 0x0c, "STA_REMOVE_CMD"), ("MAC_CONF", 3, 0xf6, "MISSED_BEACONS_NOTIF"), ("MAC_CONF", 3, 0xfb, "SESSION_PROTECTION_NOTIF"),
        ("DATA_PATH", 5, 0x17, "SCD_QUEUE_CONFIG_CMD"), ("DATA_PATH", 5, 0x1d, "SCD_QUEUE_CFG(rsp)"),
        ("REGULATORY", 12, 0x00, "NVM_ACCESS_COMPLETE"), ("REGULATORY", 12, 0xfe, "PNVM_INIT_COMPLETE_NTFY")]
for g, gi, c, n in rows:
    cv, nv = ver.get((gi, c), (None, None))
    print("%-12s 0x%02x 0x%02x %-28s cmd_ver=%s notif_ver=%s" % (g, gi, c, n, cv, nv))
