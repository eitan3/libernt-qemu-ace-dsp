# WIFI-6c, item 6b — the "not ready" case: options, and the smallest honest change

The 6a headline 3: with the firmware not running, iwlbe keeps the adapter visible (iwlbe.c:409), every
scan "completes", the list is empty, and both GUIs say "No networks found" — never "the adapter has no
working firmware". Nothing was implemented this round (the time box); this note is the proposal.

What already exists (no new interface):

- Since 6b (F3, `f043e098cf0`) a scan whose `SCAN_CONFIRM` carries a failure reaches the API as
  `wlan_notification_acm_scan_fail` (the service's `notify.c` path; iwlbe's `SCAN_CONFIRM` carries
  `DOT11_STATUS_INDICATION`). A failed scan is therefore already visible to any client that registers
  for ACM notifications (`WlanRegisterNotification(WLAN_NOTIFICATION_SOURCE_ACM)`, `dll/win32/wlanapi`).
- Both GUIs already hold a `WlanSession` with a client handle (page_network.cpp:23, trayflyouts.cpp).

| option | what | new interface? | proof |
|---|---|---|---|
| **(a) the GUIs say what the scan said** | Settings and the tray register for ACM notifications and keep the interface's latest scan outcome; while the latest scan *failed* and the list is empty, the empty-state row reads "The adapter could not scan for networks. Its driver or firmware may not be running." (new string, `IDS_WIFI_SCAN_FAILED`) instead of "No networks found"; the tray's flyout likewise, with its existing "no networks" line replaced by the failure line. A successful scan clears it. | none (ACM notifications and both existing sessions) | a vwifi fixture hook that fails a scan: a second IHV vendor command `{ 'V', 0x02, count }` ("fail the next count scans": `VWifiIndicateScanConfirm(Adapter, NDIS_STATUS_FAILURE)`) — the 6a F9 proposal; then a VM screenshot of each GUI with the hook armed, and `wlanscan` showing `scan_fail`. The hook also gives the `scan_fail` path its missing vwifi proof (6b's unproven list). |
| (b) a "hardware status" query | a new `wlan_intf_opcode_*` through `WlanQueryInterface` (service RPC + wlanapi export) carrying `OID_GEN_HARDWARE_STATUS` or the last scan status | yes (a new opcode in the public API surface and an RPC) | — |
| (c) the interface state `not_ready` | the service reports `wlan_interface_state_not_ready` while the last scan failed | none in the API surface, but it is invented semantics: the Native 802.11 contract keeps an initialized, unassociated adapter "disconnected"; a client that keys on `not_ready` would refuse to open the page at all | — |

**(a) is the smallest honest change and needs no new interface.** Size: ~40 lines in each GUI (the
notification callback, one `bool LastScanFailed` per page/flyout, the empty-state text) and one string
per GUI (`resource.h` + `lang/en-US.rc` for Settings; the tray's own resource), plus the fixture hook
(10 lines in vwifi's `OID_DOT11_NIC_SPECIFIC_EXTENSION`, next to the hidden-BSS command).

Item 6a (security types) — what the GUIs "offer" today: neither has a security-type chooser; both
build the profile XML from the BSS's advertised auth/cipher (`AuthName`/`CipherName`, page_network.cpp:391-415,
trayflyouts.cpp:8548-8566), so a network advertising WPA1-PSK, WEP or shared key gets a Connect button
that ends in the class driver's rejection (`control.c:389-460`: OPEN, WPA2-PSK and WPA3-SAE only).
The honest change for both: `ConnectWifi` / the tray's `SaveProfile` return `ERROR_NOT_SUPPORTED`
before building the XML for `DOT11_AUTH_ALGO_WPA_PSK`, `DOT11_AUTH_ALGO_80211_SHARED_KEY` and the WEP
ciphers (the enterprise `RSNA`/`WPA` case already does), the row's detail says "Unsupported security"
(new string `IDS_WIFI_UNSUPPORTED_SECURITY`), and Connect is disabled; the parser keeps reading every
type (profile.c) — a comment cites control.c. When the "Add network" dialog arrives (items 4 and 5), its
security list is Open, WPA2-Personal, WPA3-Personal, for the same reason. Not done this round.
