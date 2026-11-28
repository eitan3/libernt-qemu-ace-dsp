#!/usr/bin/env python3
"""WIFI-3 Part R: every DPRINT/DPRINT1 call of drivers/network/dd/iwlbe/*.c against its
argument types. Read-only. Rules (Windows x64 varargs: each argument takes a register or an
8-byte slot; the logger reads sizeof(type) bytes per conversion):
  - a %s needs a narrow string (char *), %ws a wide string: an integer or the other width is a
    crash or garbage;
  - %d %i %u %x %X %o (also with l: long is 32-bit on Windows) need an integer of at most 32 bits;
    %lld %lli %llu %llx need 64 bits; %p a pointer; %c an integer;
  - the number of conversions must equal the number of arguments (a %s reading past the last
    argument dereferences whatever is in the next register).
"""
import re, sys
from pathlib import Path

root = Path(sys.argv[1]).resolve()
drv = root / 'drivers/network/dd/iwlbe'

def strip_comments(t):
    t = re.sub(r'/\*.*?\*/', lambda m: re.sub(r'[^\n]', ' ', m.group()), t, flags=re.S)
    return re.sub(r'//[^\n]*', '', t)

def line_of(t, off):
    return t.count('\n', 0, off) + 1

# ---- struct field types from the headers (typedef struct _X { TYPE Field; ... } X, *PX;)
fields = {}   # struct tag -> {field: type}
for h in ('iwlbe.h', 'iwlfw.h', 'iwlhw.h'):
    t = strip_comments((drv / h).read_text(errors='replace'))
    for m in re.finditer(r'typedef\s+struct\s+_(\w+)\s*\{(.*?)\}\s*\w+', t, flags=re.S):
        body, tag = m.group(2), m.group(1)
        fd = {}
        for d in re.finditer(r'^\s*([A-Za-z_][\w\s]*?[\s\*])\s*(\w+)\s*((?:\[[^\]]*\]\s*)+)?;', body, flags=re.M):
            fd[d.group(2)] = re.sub(r'\s+', ' ', d.group(1)).strip() + (' *' if d.group(3) else '')
        fields[tag] = fd

# ---- typedefs of the headers: alias -> base
aliases = {}
for h in ('iwlbe.h', 'iwlfw.h', 'iwlhw.h'):
    t = strip_comments((drv / h).read_text(errors='replace'))
    for m in re.finditer(r'typedef\s+([^;{}]+?)\s+(\w+)\s*;', t):
        base, alias = m.group(1).strip(), m.group(2)
        if alias not in ('IWL_ADAPTER', ) and not base.startswith('enum') and '*' not in base and '[' not in base:
            aliases[alias] = re.sub(r'\s+', ' ', base)
# the kernel's own
aliases.update({'NDIS_STATUS': 'ULONG', 'NTSTATUS': 'LONG', 'UCHAR': 'unsigned char', 'CHAR': 'char',
                'USHORT': 'unsigned short', 'SHORT': 'short', 'ULONG': 'unsigned int', 'LONG': 'int',
                'BOOLEAN': 'unsigned char', 'ULONGLONG': 'unsigned long long', 'LONGLONG': 'long long',
                'ULONG64': 'unsigned long long', 'LONG64': 'long long', 'ULONG_PTR': 'unsigned long long',
                'SIZE_T': 'unsigned long long', 'int': 'int', 'unsigned': 'unsigned int', 'void': 'void',
                'NDIS_HANDLE': 'void *', 'PVOID': 'void *', 'PUCHAR': 'unsigned char *', 'PCSTR': 'const char *',
                'PSTR': 'char *', 'PCWSTR': 'const wchar_t *', 'PUINT': 'unsigned int *'})

def base_type(t):
    t = re.sub(r'\s+', ' ', t).strip()
    seen = 0
    while t in aliases and seen < 8:
        t = aliases[t]; seen += 1
    t = t.replace('unsigned long long int', 'unsigned long long').replace('volatile ', '').replace('const ', '')
    return t

WIDTH = {   # base type -> bits; '*' handled separately
    'char': 8, 'unsigned char': 8, 'signed char': 8, 'short': 16, 'unsigned short': 16,
    'int': 32, 'unsigned int': 32, 'unsigned': 32, 'long': 32, 'unsigned long': 32,
    'long long': 64, 'unsigned long long': 64, 'wchar_t': 16, 'void': 0,
}
def width(t):
    t = base_type(t)
    if t.endswith('*'):
        return 'ptr'
    if re.fullmatch(r'enum\s*\w+|enum', t):
        return 32
    return WIDTH.get(t, None)

# ---- functions: name -> (return type, params {name: type}); locals per function
funcs = {}
sources = {}
for c in sorted(drv.glob('*.c')):
    raw = c.read_text(errors='replace')
    t = strip_comments(raw)
    sources[c.name] = t
    lines = t.split('\n')
    i = 0
    while i < len(lines):
        l = lines[i]
        # a type (or 'static') at column 0, then the name at column 0 followed by '('
        if re.fullmatch(r'(static|NTSTATUS|VOID|ULONG|BOOLEAN|USHORT|UCHAR|PVOID|NDIS_STATUS|PULONG|PUCHAR|int|void|unsigned int)\s*', l):
            j = i + 1
            while j < len(lines) and (lines[j].strip() == '' or re.fullmatch(r'NTAPI|static|INLINE', lines[j].strip())):
                j += 1
            if j < len(lines) and (l.strip() == 'static' or True):
                # collect return type: from i (skipping static) to j-1
                rt = ' '.join(x.strip() for x in lines[i:j] if x.strip() != 'static') or 'int'
                m = re.match(r'(\w+)\s*\((.*)$', lines[j])
                if m:
                    name = m.group(1)
                    # parameter list to the matching ')'
                    rest = '\n'.join(lines[j:])
                    depth, k = 0, len(m.group(0)) - 1
                    # find the ')' closing the parameter list
                    pl = rest[rest.index('('):]
                    d, e = 0, 0
                    for e, ch in enumerate(pl):
                        if ch == '(':
                            d += 1
                        elif ch == ')':
                            d -= 1
                            if d == 0:
                                break
                    params_txt = pl[1:e]
                    params_txt = re.sub(r'(?<!\w)_\w+[ \t]*(\([^)]*\))?[ \t]*', ' ', params_txt)   # SAL annotations (whole tokens only)
                    params = {}
                    for p in params_txt.split(','):
                        p = p.strip()
                        if not p or p == 'void':
                            continue
                        pm = re.match(r'(.+?)\s*(\*+)\s*(\w+)$|(.+)\s+(\w+)$', p)
                        if pm:
                            if pm.group(2):
                                params[pm.group(3)] = pm.group(1).strip() + ' ' + pm.group(2)
                            else:
                                params[pm.group(5)] = pm.group(4).strip()
                    # body: from the '{' after params to its match
                    b = rest.index('{', e)
                    d, f = 0, 0
                    for f in range(b, len(rest)):
                        if rest[f] == '{':
                            d += 1
                        elif rest[f] == '}':
                            d -= 1
                            if d == 0:
                                break
                    body = rest[b:f + 1]
                    locals_ = {}
                    for bl in body.split('\n'):
                        lm = re.match(r'^ {4,}((?:static[ \t]+|const[ \t]+)*[A-Za-z_]\w*(?:[ \t]+(?:int|long))?[ \t]*\**)(?:[ \t]+(\*+[ \t]*)?|(\*+[ \t]*))(\w+(?:\[[^\]]*\])?(?:[ \t]*=[^,;]+)?(?:,[ \t]*\**\w+(?:\[[^\]]*\])?(?:[ \t]*=[^,;]+)?)*)[ \t]*;', bl)
                        if lm and lm.group(1).split()[0] not in ('return', 'if', 'else', 'while', 'for', 'case', 'break', 'goto', 'sizeof', 'do', 'switch'):
                            star = lm.group(2) or lm.group(3) or ''
                            for decl in lm.group(4).split(','):
                                dm = re.match(r'[ \t]*(\*+[ \t]*)?(\w+)[ \t]*(?:\[[^\]]*\])?', decl)
                                if dm:
                                    locals_[dm.group(2)] = re.sub(r'[ \t]+', ' ', lm.group(1)).strip() + ((' ' + (star + ' ' + (dm.group(1) or '')).strip()) if (star.strip() or dm.group(1)) else '') + (' *' if re.match(r'\w+\s*\[', decl) else '')
                    funcs[name] = (rt.strip(), params, locals_)
                    i = j + (f and rest[:f].count('\n'))
        i += 1

def enclosing(t, off):
    best = None
    for name, (rt, params, locs) in funcs.items():
        m = re.search(r'\n' + re.escape(name) + r'\s*\(', t)
        if not m:
            continue
        # body start
        b = t.index('{', m.end())
        if b <= off:
            d, f = 0, 0
            for f in range(b, len(t)):
                if t[f] == '{':
                    d += 1
                elif t[f] == '}':
                    d -= 1
                    if d == 0:
                        break
            if f >= off:
                best = name
    return best

RET = {'IwlRead32': 'ULONG', 'IwlReadPrph': 'ULONG', 'IwlLe16': 'USHORT', 'IwlLe32': 'ULONG',
       'IwlLog2': 'ULONG', 'min': 'ULONG', 'max': 'LONG'}

def resolve(expr, fn):
    """-> a type string or None."""
    e = re.sub(r'\s+', ' ', expr).strip()
    if re.fullmatch(r'L?"(?:[^"\\]|\\.)*"', e):
        return 'wchar_t *' if e.startswith('L') else 'char *'
    if re.fullmatch(r'-?(0x[0-9a-fA-F]+|\d+)([uUlL]*)', e):
        return 'int'
    if re.fullmatch(r"'.'", e):
        return 'int'
    e = e.replace('(ULONG)', ' (unsigned int) ').replace('(LONG)', ' (int) ').replace('(UCHAR)', ' (unsigned char) ').replace('(USHORT)', ' (unsigned short) ').strip()
    m = re.fullmatch(r'\(\s*([\w\s\*]+?)\s*\)\s*(.+)', e)
    if m and not re.search(r'[+\-*/<>=&|]', m.group(1)) and m.group(1).split()[0] in ('unsigned', 'int', 'ULONG', 'LONG', 'UCHAR', 'USHORT', 'ULONGLONG', 'char', 'short', 'long', 'void', 'NTSTATUS'):
        return base_type(m.group(1)) + (' *' if m.group(2).startswith('&') else '')
    m = re.fullmatch(r'(\w+)\s*\((.*)\)', e, flags=re.S)
    if m and m.group(1) in RET:
        return RET[m.group(1)]
    if m and m.group(1) in funcs:
        return funcs[m.group(1)][0]
    if e == 'IWL_FIRMWARE_PATH':
        return 'wchar_t *'
    if re.match(r'CSR_HW_(REV|RFID)_(TYPE|STEP)\(', e):
        return 'unsigned int'
    if e == 'Value->uKeyIndex':     # DOT11_CIPHER_DEFAULT_KEY_VALUE / key-mapping value: ULONG (psdk/windot11.h:1259, 2029)
        return 'unsigned int'
    if e == 'Length >= DOT11_HEADER_LENGTH + 2 ? (Body[0] | (Body[1] << 8)) : 0':
        # hand-verified: Body is a const UCHAR * (mlme.c:517), so each element is promoted to int
        return 'int'
    if e in ('Adapter->SaeParams.Status', 'Adapter->SaeParams.HaveStatus'):   # NWIFI_SAE_PARAMS (libernt/nwifi_sae.h:35-36)
        return 'unsigned int' if e.endswith('Status') else 'unsigned char'
    # an element of a pointer or array parameter: var[i]
    m = re.fullmatch(r'([A-Za-z_]\w*)\s*\[[^\]]*\]', e)
    if m and fn in funcs:
        vt = funcs[fn][1].get(m.group(1)) or funcs[fn][2].get(m.group(1))
        if vt and base_type(vt).endswith('*'):
            return base_type(vt)[:-1].strip()
    # a bitwise or arithmetic combination: both sides integers -> the wider
    m = re.fullmatch(r'(.+?)\s*(?:(?<![&|])&(?![&=])|(?<![|])\|(?![|=])|\^|\+(?!\+)|-(?![>=-])|<<|>>)\s*(\S.*)', e)
    if m and not re.search(r'[&|^+<>=-]', m.group(2)):
        a, b = resolve(m.group(1).strip(), fn), resolve(m.group(2).strip(), fn)
        if a and b and width(a) in (8, 16, 32, 64) and width(b) in (8, 16, 32, 64):
            return a if (width(a) >= width(b)) else b
        if a and re.fullmatch(r'-?(0x[0-9a-fA-F]+|\d+)', m.group(2).strip()):
            return a if width(a) >= 32 else 'int'
    # a member chain: var->a.b[i] -- descend the struct map field by field
    chain = re.fullmatch(r'([A-Za-z_]\w*)((?:\s*(?:->|\.)\s*\w+(?:\[[^\]]*\])*)+)', e)
    if chain:
        var, typ = chain.group(1), None
        if fn in funcs:
            typ = funcs[fn][1].get(var) or funcs[fn][2].get(var)
        if typ is None:
            return None
        typ = base_type(typ)
        for fld, idx in re.findall(r'(?:->|\.)\s*(\w+)((?:\[[^\]]*\])*)', chain.group(2)):
            tag = re.sub(r'^P(IWL_\w+)$', r'\1', typ.strip().rstrip('*').strip())
            fd = fields.get(tag)
            if fd is None or fld not in fd:
                return None
            typ = base_type(fd[fld])
            if idx and typ.endswith('*'):
                typ = typ[:-1].strip()   # an element of an array field
        return typ
    if re.fullmatch(r'\(\s*ULONG\s*\)\s*\(?.*', e):
        return 'unsigned int'
    m = re.fullmatch(r'(.+?)\s*\?\s*(.+?)\s*:\s*(.+)', e)
    if m:   # ternary: both arms the same kind; integers take the wider
        a, b = resolve(m.group(2), fn), resolve(m.group(3), fn)
        if a == b:
            return a
        if a and b and width(a) in (8, 16, 32, 64) and width(b) in (8, 16, 32, 64):
            return a if width(a) >= width(b) else b
        return None
    if fn in funcs:
        vt = funcs[fn][1].get(e) or funcs[fn][2].get(e)
        if vt:
            return base_type(vt)
    return None

SPEC = re.compile(r'%(?:(\d+)\$)?([-+ #0]*)(\d+|\*)?(?:\.(\d+|\*))?(hh|h|ll|l|L|w|I64|I32|z|t|j)?([diouxXeEfgGaAcspn%])')

def check_conv(spec, typ, out):
    _, flags, width_, _prec, length, conv = spec
    if conv == '%':
        return
    w = width(typ) if typ else None
    label = f'%{length or ""}{conv} <- {typ}'
    if conv in 'diouxX':
        need = 64 if length in ('ll', 'I64', 'j') else 32
        if w is None or w == 'ptr':
            out.append(('BAD', label + ' (not a resolved integer)'))
        elif w == 64 and need == 32:
            out.append(('WARN', label + ' (64-bit value through a 32-bit conversion: truncated print)'))
        elif w < 64 and need == 64:
            out.append(('BAD', label + ' (32-bit value through a 64-bit conversion)'))
        else:
            out.append(('ok', label))
    elif conv == 'c':
        out.append(('ok' if w and w <= 32 else 'BAD', label))
    elif conv in 'sp':
        if conv == 'p':
            out.append(('ok', label))
        else:
            narrow = typ and ('char *' in typ or typ.endswith('*') and 'wchar' not in typ)
            wide = typ and 'wchar' in typ
            if length in ('l', 'w') or (flags and False):
                out.append(('ok' if wide else 'BAD', label + ' (wide expected)'))
            else:
                out.append(('ok' if narrow else 'BAD', label + ' (narrow string expected)'))
    elif conv in 'eEfgGaA':
        out.append(('WARN', label + ' (float; not checked)'))
    else:
        out.append(('WARN', label))

def split_args(s):
    args, d, cur, instr = [], 0, '', False
    i = 0
    while i < len(s):
        ch = s[i]
        if instr:
            cur += ch
            if ch == '\\':
                cur += s[i + 1]; i += 2; continue
            if ch == '"':
                instr = False
        elif ch == '"':
            instr = True; cur += ch
        elif ch in '([{':
            d += 1; cur += ch
        elif ch in ')]}':
            d -= 1; cur += ch
        elif ch == ',' and d == 0:
            args.append(cur.strip()); cur = ''
        else:
            cur += ch
        i += 1
    if cur.strip():
        args.append(cur.strip())
    return args

def balanced(t, open_paren):
    d = 0
    for i in range(open_paren, len(t)):
        if t[i] == '(':
            d += 1
        elif t[i] == ')':
            d -= 1
            if d == 0:
                return i
    return None

total, bad, warn = 0, [], []
for fname, t in sources.items():
    for m in re.finditer(r'\bDPRINT\d?\s*\(', t):
        end = balanced(t, m.end() - 1)
        inner = t[m.end():end]
        args = split_args(inner)
        if not args:
            continue
        fmt = ''.join(re.findall(r'"(?:[^"\\]|\\.)*"', args[0]))
        rest = args[1:]
        specs = [s for s in SPEC.findall(fmt) if s[4] != '%']
        stars = sum(1 for s in specs if s[2] == '*' or s[3] == '*')   # a * width or precision takes an argument
        ln = line_of(t, m.start())
        fn = enclosing(t, m.start())
        results = []
        if len(specs) + stars != len(rest):
            bad.append(f'{fname}:{ln}: {len(specs)} conversions (+{stars} for *) but {len(rest)} arguments: {fmt.strip()[:90]}')
        args_for = list(rest)
        for s in specs:
            if s[2] == '*':
                del args_for[0]
            if s[3] == '*':
                del args_for[0]
        for s, a in zip(specs, args_for):
            typ = resolve(a, fn)
            check_conv(s, typ, results)
        total += 1
        for kind, label in results:
            (bad if kind == 'BAD' else warn if kind == 'WARN' else []).append(f'{fname}:{ln}: {label}   [{fn}]') if kind != 'ok' else None
        summary = ' | '.join(f'{k}:{l}' for k, l in results) or 'no conversions'
        print(f'{fname}:{ln} [{fn}] {fmt.strip()[:70]!r}\n      {summary}')

print(f'\n{total} DPRINT calls scanned')
print(f'BAD {len(bad)}')
for b in bad:
    print('  ' + b)
print(f'WARN {len(warn)}')
for w in warn:
    print('  ' + w)
sys.exit(1 if bad else 0)
