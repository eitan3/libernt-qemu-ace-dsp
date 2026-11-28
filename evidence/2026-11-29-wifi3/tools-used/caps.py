#!/usr/bin/env python3
"""ENABLED_CAPABILITIES (TLV 30) of the real firmware file, read-only."""
import struct, sys
d = open(sys.argv[1], 'rb').read()
u32 = lambda o: struct.unpack_from('<I', d, o)[0]
off, caps = 88, {}
while len(d) - off >= 8:
    t, l = u32(off), u32(off + 4)
    off += 8
    if t == 30 and l >= 8:
        caps[u32(off)] = u32(off + 4)
    off += (l + 3) & ~3
    if off > len(d):
        break
for k in sorted(caps):
    print(f"capa[{k}] = {caps[k]:#010x}")
c = caps.get(1, 0)
print(f"FRAGMENTED_PNVM_IMG (capa 32 = capa[1] bit 0): {(c >> 0) & 1}")
print(f"LAR? (not needed). capa[0] bit 0..31 = {caps.get(0,0):#010x}")
