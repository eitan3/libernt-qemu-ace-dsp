# Table 2 — the class-driver ↔ miniport contract for our driver (WIFI-6a)

Source of truth: what **nwifi** (the ExtSTA class driver, `drivers/network/nwifi`) sends and consumes,
read from its source. Reference miniport: **vwifi**. Ours: **iwlbe**. Verdict column: ✓ same behaviour;
△ works but deviates from the contract; ✗ missing/wrong. Line numbers are at `079bbab4002`.

## OIDs nwifi sends to the miniport

| # | OID (type, who sends it) | What nwifi expects | vwifi | iwlbe | Verdict |
|---|---|---|---|---|---|
| O1 | `OID_DOT11_CURRENT_OPERATION_MODE` (set, filter.c:361 at attach) | accepted for EXTENSIBLE_STATION | stores it (oid.c:~672) | accepts EXTSTA only, else `INVALID_DATA` (oid.c:~590) | ✓ |
| O2 | `OID_DOT11_SUPPORTED_UNICAST_ALGORITHM_PAIR` (query, msm.c:494 `NwifiAuthCipherSupported` before every connect; control.c:671 for `WlanQueryInterface`) | a `DOT11_AUTH_CIPHER_PAIR_LIST`; on failure nwifi **assumes supported** | `NOT_SUPPORTED` (not in its table) | `NOT_SUPPORTED` | ✗ both: `wlan_intf_opcode_supported_infrastructure_auth_cipher_pairs` fails on both; the connect path tolerates it (Table 1 D14). Fix F7 |
| O3 | `OID_DOT11_DESIRED_BSS_TYPE` (set, msm.c:~514; INIT-only) | `DOT11_BSS_TYPE`; refused with `INVALID_STATE` in OP | ✓ (`VWifiIsInitOnlyOid` oid.c:648 refuses in OP) | infra/any only (`independent` → `NOT_SUPPORTED`); **no INIT-only check** | △ (nwifi sends infra only; the missing INIT/OP rule is harmless today) |
| O4 | `OID_DOT11_DESIRED_SSID_LIST` (set, msm.c:380; one SSID or zero-length) | `DOT11_SSID_LIST` | ✓ | ✓ (oid.c:~700; zero-length → "any") | ✓ |
| O5 | `OID_DOT11_DESIRED_BSSID_LIST` (set, msm.c:402; one BSSID or broadcast) | `DOT11_BSSID_LIST` | ✓ | ✓ | ✓ |
| O6 | `OID_DOT11_ENABLED_AUTHENTICATION_ALGORITHM` (set, msm.c:430) | `DOT11_AUTH_ALGORITHM_LIST` | ✓ (stores [0]) | OPEN / RSNA_PSK / SAE only, else `NOT_SUPPORTED` (oid.c:666) | ✓ (nwifi sends only those, control.c:458) |
| O7 | `OID_DOT11_ENABLED_UNICAST_CIPHER_ALGORITHM` / `_MULTICAST_` (set, msm.c:858/867) | `DOT11_CIPHER_ALGORITHM_LIST` | ✓ | ✓ (no validation) | ✓ |
| O8 | `OID_DOT11_PRIVACY_EXEMPTION_LIST` (set, msm.c:891 for secure connects; failure only logged) | EAPOL exempt until the PTK exists | `NOT_SUPPORTED` (log: 0xC00000BB) | `NOT_SUPPORTED` | ✗ both. With software crypto (iwlbe) unneeded; a hardware-crypto path needs it |
| O9 | `OID_DOT11_SCAN_REQUEST` (set, msm.c:557/597): `DOT11_SCAN_REQUEST_V2`, `dot11_scan_type_auto`, BSSID broadcast, **one SSID** (directed) or zero-length (broadcast) | SUCCESS or PENDING; completion via `NDIS_STATUS_DOT11_SCAN_CONFIRM`; results via ENUM_BSS_LIST | PENDING → `SCAN_CONFIRM(SUCCESS)` after `VWIFI_SCAN_DELAY_MS`; **the SSID is ignored** (oid.c:540-577) | SUCCESS synchronously (oid.c:553-585) → `SCAN_CONFIRM` always **SUCCESS**, even when `IwlFirmwareScan` failed (mlme.c:913); `FAILURE` only when `!HardwareReady`; the SSID is kept and passed to the firmware | △ (DUT never reports a firmware scan failure — Table 1 A4; directed scan untestable on vwifi — A6) |
| O10 | `OID_DOT11_ENUM_BSS_LIST` (method, msm.c:615/643; 16 KB, grows on `BUFFER_TOO_SHORT` + `BytesNeeded`) | `DOT11_BYTE_ARRAY` of packed `DOT11_BSS_ENTRY` + IEs (RSSI, channel, beacon period, capability, host timestamp) | ✓ (`VWifiBuildBssList` engine.c:~200) | ✓ (`IwlBuildBssList` mlme.c:768, expiry by `LastSeen`; `uPhyId = 0`) | ✓ |
| O11 | `OID_DOT11_CONNECT_REQUEST` (set, msm.c:919/923; **no payload**; INIT-only) | SUCCESS or PENDING; the miniport runs scan/join/auth/assoc and indicates | ✓ (SUCCESS, job in 50 ms; refused in OP) | ✓ (SUCCESS, queued; refused when the radio is off, oid.c:753) | ✓ |
| O12 | `OID_DOT11_DISCONNECT_REQUEST` (set, msm.c:297/960/985/1021) | SUCCESS or PENDING; **completion after the DISASSOCIATION indication** (nwifi blocks on PENDING, filter.c:77); `INVALID_STATE` when not associated (nwifi uses it to decide a RESET, msm.c:1028-1050) | ✓ PENDING, completes in the disconnect job **after** the indication (oid.c:620-640, engine.c:805-830); `INVALID_STATE` when not connected (oid.c:612) | ✗ **SUCCESS synchronously**, the leave happens later in the command thread (`IwlLeave` mlme.c:1433-1471); never `INVALID_STATE` | ✗ **The real mismatch.** `NwifiMsmConnect` on an associated adapter: `NwifiMsmDisconnectLower` returns at once → nwifi sets State = Associating and sends CONNECT_REQUEST → iwlbe then runs the queued leave → DISASSOCIATION arrives in Associating → nwifi drops to Idle and **refuses** the following ASSOCIATION_COMPLETION (msm.c:1186) → DISCONNECT_REQUEST. Effect on the DUT: **choosing another network while connected fails**; an explicit disconnect first works. Fix F1 |
| O13 | `OID_DOT11_RESET_REQUEST` (method, msm.c:1028; fallback to INIT when DISCONNECT fails with `INVALID_STATE`) | `DOT11_STATUS_INDICATION{uStatusType = DOT11_STATUS_RESET_CONFIRM, ndisStatus}` written to the output buffer | ✓ (oid.c:1005) | ✗ as a method: queues a disconnect, writes nothing (oid.c:884); as a set: oid.c:761 | ✗ (benign today because O12 never returns `INVALID_STATE`, so nwifi never sends it) |
| O14 | `OID_DOT11_CIPHER_DEFAULT_KEY` (set, supplicant.c:368-474): GTK (CCMP/TKIP) and IGTK (BIP) | accepted, installed | acknowledged, unused (oid.c:848) | CCMP group keys + BIP only; **TKIP → `NOT_SUPPORTED`** (oid.c:459) | △ (Table 1 B3) |
| O15 | `OID_DOT11_CIPHER_DEFAULT_KEY_ID` (set, supplicant.c:427) | accepted | ✓ | ✓ (stores nothing) | ✓ |
| O16 | `OID_DOT11_CIPHER_KEY_MAPPING_KEY` (set, supplicant.c:302/358): PTK (CCMP/TKIP) and delete | accepted, installed | acknowledged, unused | **CCMP only**, one pairwise key (no per-peer table), delete clears it (oid.c:506) | △ (TKIP) |
| O17 | `OID_DOT11_EXTSTA_CAPABILITY` (query, control.c:736 — `IOCTL_NWIFI_QUERY_CAPABILITY` **fails** without it) | `DOT11_EXTSTA_CAPABILITY` (`uDesiredSSIDListSize`, `uDesiredBSSIDListSize`, …) | ✓ | ✗ `NOT_SUPPORTED` | ✗ `WlanGetInterfaceCapability` fails on the DUT (Table 1 D13). Fix F7 |
| O18 | `OID_DOT11_SUPPORTED_PHY_TYPES` (query, control.c:753) | `DOT11_SUPPORTED_PHY_TYPES` (**no NDIS header**) | ✓ | ✗ returns a `DOT11_PHY_TYPE_LIST` **with** a header (oid.c:197, FIXME) | ✗ (unreachable today because O17 fails first). Fix F7 |
| O19 | `OID_DOT11_MULTI_DOMAIN_CAPABILITY_IMPLEMENTED` (query, optional, control.c:765) | BOOLEAN | `NOT_SUPPORTED` → 802.11d "off" | `NOT_SUPPORTED` | ✓ (optional) |
| O20 | `OID_DOT11_NIC_SPECIFIC_EXTENSION` (method, control.c:317 — `WlanIhvControl(driver)`) | IHV buffer in / out | ✓ byte-reversal echo (oid.c:958) — a test channel, not a BSS control | ✗ `NOT_SUPPORTED` | ✗ `WlanIhvControl` fails on the DUT (Table 1 D12). Fix F7 |
| O21 | `OID_DOT11_MAC_ADDRESS` / `OID_GEN_CURRENT_PACKET_FILTER` (filter.c:354/371 at attach) | address / filter | ✓ | ✓ | ✓ |

Neither miniport implements `OID_DOT11_PRIVACY_EXEMPTION_LIST`, `OID_DOT11_SUPPORTED_UNICAST_ALGORITHM_PAIR`
or `OID_DOT11_MULTI_DOMAIN_CAPABILITY_IMPLEMENTED`; vwifi answers 34 OIDs, iwlbe 32 of those (missing O17, O20).

## Indications nwifi consumes (filter.c:473-545 → msm.c:1092-1425)

| # | Indication (payload) | What nwifi does with it | vwifi | iwlbe | Verdict |
|---|---|---|---|---|---|
| I1 | `NDIS_STATUS_LINK_STATE` (`NDIS_LINK_STATE`: `MediaConnectState`, `Xmit/RcvLinkSpeed`) | link speed; re-raises the virtual 802.3 link when both sides are up (filter.c:480-515) | ✓ (engine.c:~480) | ✓ (mlme.c:113) | ✓ |
| I2 | `NDIS_STATUS_DOT11_SCAN_CONFIRM` (`DOT11_STATUS_INDICATION.ndisStatus`) | work item → ENUM_BSS_LIST → `ScanComplete(status)` (msm.c:1100-1130) | ✓ SUCCESS | ✓ SUCCESS (even on firmware failure) / FAILURE when `!HardwareReady` | △ the service ignores the status (always `scan_complete`) |
| I3 | `NDIS_STATUS_DOT11_ASSOCIATION_START` (`MacAddr`, `SSID`) | records the BSSID/SSID, `Associating`; **ignored when Idle** ("association start without a connect request", msm.c:1154) | ✓ | ✓ (mlme.c:1330) | ✓ |
| I4 | `NDIS_STATUS_DOT11_ASSOCIATION_COMPLETION` (`uStatus`, `MacAddr`, `bPortAuthorized`, `bReAssocReq`, `uAssocReqOffset/Size`, resp) | success → `Associated`; open or `bPortAuthorized` → link up; PSK/SAE → host 4-way handshake (the request IEs seed the supplicant's RSN IE, msm.c:1236); **success in Idle is refused** with DISCONNECT_REQUEST (msm.c:1186); failure → logged only | ✓ (no IEs) | ✓ with request + response IEs (mlme.c:1348-1397; the blob starts at the capability field, which is what nwifi's 4-byte skip expects) | ✓ — the refusal is by design (a miniport must never associate unasked; vwifi's "Rejoin" fixture exercises it) |
| I5 | `NDIS_STATUS_DOT11_CONNECTION_START` | log only | never sent | ✓ (mlme.c:1315) | ✓ (harmless) |
| I6 | `NDIS_STATUS_DOT11_CONNECTION_COMPLETION` (`uStatus`) | failure → Idle, supplicant stop, link down, `ConnectComplete(fail)`; success → nothing (I4 or the handshake brings the link up) | ✓ | ✓ `UNREACHABLE`/`FAILURE` (mlme.c:1498-1565) | ✓ |
| I7 | `NDIS_STATUS_DOT11_DISASSOCIATION` (`uReason`) | PSK-mismatch detection during the handshake; absorbed while `Roaming`; else Idle + link down + `Disconnected` (msm.c:1288-1320) | ✓ (`OS` on disconnect, `PEER_DISASSOCIATED_START` in the roam) | ✓ (`OS` / `PEER_DEAUTHENTICATED` / `UNREACHABLE` from `IwlLeave`) | △ correct content; **wrong timing** when it follows a synchronous disconnect (O12) |
| I8 | `NDIS_STATUS_DOT11_ROAMING_START` / `_COMPLETION` (`DOT11_ROAMING_COMPLETION_PARAMETERS.uStatus`) | `Roaming = TRUE` → ASSOCIATION_* absorbed → `RoamingEnd`; a lost roam → Idle + link down + `Disconnected` (msm.c:1347-1400) | ✓ fake roam (engine.c:735-800) — but it fires immediately after connect (engine.c:875, Table 3) | ✗ **never raised** | ✗ no roaming is reported; the DUT's "roam" is beacon loss → DISASSOCIATION → host reconnect after 15–60 s (Table 1 B9/B10). Fix F2 |
| I9 | `NDIS_STATUS_DOT11_LINK_QUALITY` (`ucLinkQuality` 0..100 → `CurrentRssi`) | `CurrentRssi`, `LinkQuality` notification (msm.c:~1400) | ✗ never | ✗ never | ✗ the connected signal is stuck at 100 % on both (Table 1 A9). Fix F2 |
| I10 | `NDIS_STATUS_WDI_INDICATION_SAE_AUTH_PARAMS_NEEDED` ← miniport; `OID_WDI_SET_SAE_AUTH_PARAMS` → miniport | the supplicant computes the SAE crypto params for the miniport's MLME (filter.c:533, supplicant.c) | ✗ (no SAE) | ✓ (oid.c:822, mlme.c:1000-1170) | ✓ (untested) |
| I11 | `NDIS_STATUS_DOT11_PHY_STATE_CHANGED`, `NDIS_STATUS_MEDIA_CONNECT/DISCONNECT` | **ignored** (filter.c:521-529) | — | — | — |

## Who does the MLME, and do the two agree?

| Task | nwifi (class driver) | vwifi | iwlbe | Agree? |
|---|---|---|---|---|
| BSS cache, available list | yes (`NwifiAggregateBssList`) | provides ENUM_BSS_LIST | provides ENUM_BSS_LIST | ✓ |
| Connect programming (desired lists, auth/cipher, privacy exemption) | yes | stores | stores | ✓ |
| Scan scheduling | on request only (service 15/60 s) | fake scan job | firmware scan | ✓ |
| Authentication / association frames | **no** — "the lower miniport runs scan/join/auth/assoc" (msm.c:919) | fake | own MLME (`IwlAuthenticate`/`IwlAssociate`, SAE H2E) | ✓ |
| RSNA 4-way handshake, PSK derivation, PTK/GTK install | **yes** — host supplicant, EAPOL over the data path, software crypto in nwifi | fake AP side (auth.c) | delivers EAPOL up, installs keys, `SoftwareCrypto` for PSK/SAE | ✓ |
| Link supervision (beacon loss) | no | fake "AP drops the station" | `IwlCheckLink` → leave | ✓ |
| Roaming | **no** — follows the miniport's ROAMING_* only; refuses unsolicited associations | fake roam | **none** (never roams, never indicates) | ✗ (I8) |
| Disconnect completion ordering | waits for completion, expects the indication first | indication then completion | completion then indication | ✗ (O12) |
| Reconnect after a loss | service-side only (15–60 s) | n/a | n/a | — |

## On the device under test after "NWIFI: interface N MAC … ready" with the firmware not running

`IwlMiniportInitializeEx` keeps the adapter visible on purpose (iwlbe.c:409-411, "present, firmware not
running"): `HardwareReady = FALSE` (iwlbe.c:442), the command thread runs (iwlbe.c:429), and nwifi
attaches (filter.c:376). Then, with wlansvc up:

| Step | What happens | What the user sees |
|---|---|---|
| enumerate | `IOCTL_NWIFI_ENUM_INTERFACES` lists it (GUID from the adapter) | the adapter in Settings and the tray, radio "on", "Not connected" |
| `WlanGetInterfaceCapability` | `IOCTL_NWIFI_QUERY_CAPABILITY` → `OID_DOT11_EXTSTA_CAPABILITY` → `NOT_SUPPORTED` | an error if anything asks (nothing in the GUI does today) |
| scan (every 15–60 s, or the Scan button) | `OID_DOT11_SCAN_REQUEST` → SUCCESS → command thread → `SCAN_CONFIRM(FAILURE)` (mlme.c:1617-1621) → nwifi clears `ScanInProgress`, ENUM_BSS_LIST (empty) → service `scan_complete` **with an empty list** (the status is ignored) | "No networks found" — **the real fault (no firmware) is invisible** |
| `WlanConnect(profile)` | the six OIDs succeed (they only store values), the host supplicant starts, CONNECT_REQUEST → `CONNECTION_COMPLETION(FAILURE)` → nwifi Idle → service `connection_attempt_fail`, reason `ASSOCIATION_FAILURE` | tray: "Can't connect"; Settings: nothing (async) |
| afterwards | the profile stays; the auto-config loop retries every ≥30 s (each retry: SET_KEY, supplicant start/stop) | no change; a quiet retry loop in the driver log |

What would make this honest: the service passing the scan failure through as `scan_fail` (and the
GUI saying "adapter not ready"); `OID_GEN_HARDWARE_STATUS` already reports `NdisHardwareStatusInitializing`
(oid.c:301) — nothing reads it. Fix F9.
