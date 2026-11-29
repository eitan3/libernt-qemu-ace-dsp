#pragma once
/* WIFI-7 host shim for the reference headers' kernel types */
#include <linux/bits.h>
typedef unsigned char __u8;
typedef signed char __s8;
typedef unsigned short __u16;
typedef unsigned int __u32;
typedef unsigned long long __u64;
typedef __u16 __le16;
typedef __le16 __be16;
typedef __u32 __le32;
typedef __u32 __be32;
typedef __u64 __le64;
typedef __u64 __be64;
typedef unsigned short u16;
typedef unsigned int u32;
typedef unsigned long long u64;
typedef unsigned char u8;
typedef signed char s8;
typedef _Bool bool;
#define __packed __attribute__((packed))
#define __aligned(n) __attribute__((aligned(n)))
#define __counted_by_le(n)
#define __bitwise
#define __force
#define ETH_ALEN 6
#define IEEE80211_MAX_SSID_LEN 32
#define DECLARE_FLEX_ARRAY(t, n) __typeof__(t) n[]
#define le32_to_cpu(v) (v)
#define le16_to_cpu(v) (v)
#define le64_to_cpu(v) (v)
#define cpu_to_le32(v) (v)
#define cpu_to_le16(v) (v)
#define cpu_to_le64(v) (v)
#define BUILD_BUG_ON(x)
#define WARN_ON(x) (x)
#define WARN_ON_ONCE(x) (x)
#define ARRAY_SIZE(a) (sizeof(a) / sizeof((a)[0]))
#define BIT_ULL_MASK(n) (1ULL << (n))
/* the nl80211 interface types fw/file.h names for its debug-configuration mask */
#define NL80211_IFTYPE_UNSPECIFIED 0
#define NL80211_IFTYPE_ADHOC 1
#define NL80211_IFTYPE_STATION 2
#define NL80211_IFTYPE_AP 3
#define NL80211_IFTYPE_P2P_CLIENT 4
#define NL80211_IFTYPE_P2P_GO 5
#define NL80211_IFTYPE_P2P_DEVICE 6
/* the reference tx.h ends three structures with a flexible struct ieee80211_hdr: a complete
 * placeholder is all the compiler needs for the offsets before it */
struct ieee80211_hdr { u8 placeholder[24]; } __packed;
