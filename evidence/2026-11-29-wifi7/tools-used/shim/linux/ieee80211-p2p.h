#pragma once
/* WIFI-7 host shim: the one kernel type the reference mac-cfg.h embeds (its probe-response
 * notification, which this pass does not verify); the kernel's own layout, needed only so
 * the reference header compiles. */
#include <linux/types.h>
struct ieee80211_p2p_noa_desc {
	u8 count;
	u8 duration[4];
	u8 interval[4];
	u8 start_time[4];
} __packed;
