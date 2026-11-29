#!/usr/bin/env python3
"""List every SEC_RT section's destination address and length of a .ucode (read-only);
print the merged [dst, dst+len) ranges per CPU group and the TLV-68 table."""
import struct, sys
d = open(sys.argv[1], 'rb').read()
u32 = lambda o: struct.unpack_from('<I', d, o)[0]
off, secs, pc = 88, [], []
while len(d) - off >= 8:
    t, l = u32(off), u32(off + 4); off += 8
    if t == 19 and l >= 4:
        secs.append((u32(off), l - 4))
    elif t == 68:
        for i in range(0, l, 36):
            name = d[off + i:off + i + 32].split(b'\0')[0].decode(errors='replace')
            pc.append((name, u32(off + i + 32)))
    off += (l + 3) & ~3
groups = {'lmac': secs[:29], 'umac': secs[30:49], 'paging': secs[50:69]}
for g, s in groups.items():
    rs = sorted((a, a + n) for a, n in s)
    merged = []
    for a, b in rs:
        if merged and a <= merged[-1][1]:
            merged[-1][1] = max(merged[-1][1], b)
        else:
            merged.append([a, b])
    print(g, 'sections', len(s), 'merged dst ranges:')
    for a, b in merged:
        print(f"  0x{a:08x}-0x{b:08x} ({b-a} bytes)")
print('tlv68 pc table:')
for n, a in pc:
    print(f"  {n:12s} 0x{a:08x}")
