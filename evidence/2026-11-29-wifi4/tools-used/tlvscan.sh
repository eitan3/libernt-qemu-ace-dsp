#!/bin/bash
# Read-only: list the TLV types in the iwlwifi image and dump the CURRENT_PC table (TLV 68).
FW=<home>/Projects/LiberNT/drivers/network/dd/iwlbe/fw/iwlwifi-gl-c0-fm-c0-c109.ucode
python3 - "$FW" <<'EOF'
import struct, sys
d = open(sys.argv[1], 'rb').read()
print('size', len(d), 'magic 0x%08x' % struct.unpack_from('<I', d, 4)[0])
print('human:', d[8:72].split(b'\0')[0].decode(errors='replace'))
print('ver 0x%x build 0x%x' % struct.unpack_from('<II', d, 72))
off = 88
counts = {}
pc = None
while off + 8 <= len(d):
    t, l = struct.unpack_from('<II', d, off)
    off += 8
    data = d[off:off + l]
    counts[t] = counts.get(t, 0) + 1
    if t == 68:
        pc = data
    off += (l + 3) & ~3
print('tlv types:', sorted(counts.items()))
if pc is not None:
    n = len(pc) // 36
    print('CURRENT_PC entries:', n)
    for i in range(n):
        name = pc[i * 36:i * 36 + 32].split(b'\0')[0].decode(errors='replace')
        addr = struct.unpack_from('<I', pc, i * 36 + 32)[0]
        print('  %-32s 0x%08x' % (name, addr))
else:
    print('no TLV 68 (CURRENT_PC) in the image')
EOF
