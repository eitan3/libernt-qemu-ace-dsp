#!/usr/bin/env python3
"""Walk drivers/network/dd/iwlbe/fw/*.ucode with the same logic as fwparse.c and
trans.c's IwlCountSections/IwlBuildContextInfo. Read-only."""
import struct, sys

path = sys.argv[1]
d = open(path, 'rb').read()
u32 = lambda o: struct.unpack_from('<I', d, o)[0]
print(f"file {len(o) if False else len(d)} bytes")
assert u32(0) == 0 and u32(4) == 0x0A4C5749, "magic"
print(f"version {u32(72)}")

CPU_SEP, PAG_SEP, SKIP = 0xFFFFCCCC, 0xAAAABBBB, 0xDDDDEEEE
secs = []   # (offset_word, data_off, length)
iml = pnvm = None
off = 88
n_tlv = 0
while len(d) - off >= 8:
    t, l = u32(off), u32(off + 4)
    off += 8
    assert l <= len(d) - off, f"TLV len overrun at {off-8}"
    n_tlv += 1
    if t == 19 and l >= 4:
        secs.append((u32(off), off + 4, l - 4))
    elif t == 52:
        iml = (off, l)
    elif t == 74:
        pnvm = (off, l)
    off += (l + 3) & ~3
    if off > len(d):
        break
print(f"tlvs {n_tlv}, sections {len(secs)} (array holds {64*3+2}), iml {iml and iml[1]}, pnvm {pnvm and pnvm[1]}")

def count(start):
    i = start
    while i < len(secs) and secs[i][0] not in (CPU_SEP, PAG_SEP):
        i += 1
    return i - start

lmac = count(0)
umac = count(lmac + 1)
paging = count(lmac + umac + 2)
print(f"lmac {lmac} umac {umac} paging {paging}  (check lmac+umac+2 <= {len(secs)}: {lmac+umac+2 <= len(secs)})")
for name, base, n in (("lmac", 0, lmac), ("umac", lmac + 1, umac), ("paging", lmac + umac + 2, paging)):
    ls = [secs[base + i][2] for i in range(n)]
    print(f"  {name}: {n} sections, lengths min {min(ls) if ls else '-'} max {max(ls) if ls else '-'}, zero-length {sum(1 for x in ls if x == 0)}, total {sum(ls)}")
    print(f"     first offsets: {[hex(secs[base+i][0]) for i in range(min(n,6))]}")
print(f"  separators at {lmac} ({hex(secs[lmac][0]) if lmac < len(secs) else '-'}) and {lmac+umac+1} ({hex(secs[lmac+umac+1][0]) if lmac+umac+1 < len(secs) else '-'})")

# PNVM walk: IwlParsePnvm + IwlParsePnvmSection with MacType 0x47, RfType 0x112
if pnvm:
    p, ln = pnvm
    o = 0
    skus = []
    while ln - o >= 8:
        t, l = u32(p + o), u32(p + o + 4)
        o += 8
        if l > ln - o:
            print("PNVM: outer len overrun"); break
        if t == 64 and l >= 12:
            skus.append(struct.unpack_from('<III', d, p + o))
        o += (l + 3) & ~3
        if o > ln:
            break
    print(f"PNVM: {len(skus)} SKU TLVs")
    for s in skus[:80]:
        print(f"   sku {s[0]:08x} {s[1]:08x} {s[2]:08x}")
    # section walk for the first SKU with a hardware match
    o = 0
    while ln - o >= 8:
        t, l = u32(p + o), u32(p + o + 4)
        o += 8
        if t == 64 and l >= 12:
            o += (l + 3) & ~3
            # section
            so = 0
            rest = ln - o
            match = False; chunks = []; types = {}
            while rest - so >= 8:
                st, sl = u32(p + o + so), u32(p + o + so + 4)
                so += 8
                types[st] = types.get(st, 0) + 1
                if sl > rest - so:
                    print("   section len overrun"); break
                if st == 64:
                    break
                if st == 58 and sl >= 4:
                    v = u32(p + o + so)
                    m = (v & 0xFFFF) == 0x47 and (v >> 16) == 0x112
                    match = match or m
                    print(f"   hw_type {v & 0xFFFF:04x}:{v >> 16:04x} match={m}")
                elif st == 19:
                    if sl < 4 or u32(p + o + so) == SKIP:
                        print(f"   sec_rt skipped (len {sl}, off {hex(u32(p+o+so)) if sl>=4 else '-'})")
                    else:
                        chunks.append(sl - 4)
                elif st == 7:
                    size = u32(p + o + so + 4)
                    chunks.append(size)
                    if size != sl - 8:
                        print("   mem_desc size mismatch")
                so += (sl + 3) & ~3
                if so > rest:
                    break
            print(f"   section: types {types}, match {match}, chunks {len(chunks)} (max 64), zero-length {sum(1 for c in chunks if c == 0)}, total {sum(chunks)}, max chunk {max(chunks) if chunks else '-'}")
            break
        o += (l + 3) & ~3
        if o > ln:
            break
