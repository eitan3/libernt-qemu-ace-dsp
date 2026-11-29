#!/bin/bash
# WIFI-4: the cppcheck gate for a kernel unit whose compile rule does not follow the gate
# script's directory convention (the HAL: hal/halx86/CMakeFiles/lib_hal_generic.dir/generic/x.c.obj).
# Same define set and flags as cppcheck-gate.sh kernel; the rule is given explicitly.
# Usage: cppcheck-rule.sh TAG RULE FILE        the gate on the unit
#        cppcheck-rule.sh TAG RULE FILE --probe  additionally: is the analysis live? a copy of the
#        unit with an uninitialized read appended, analysed with the rule's own -D/-I flags
set -u
TAG=$1; RULE=$2; F=$3
R=<home>/Projects/LiberNT
O=$R/output-Clang-amd64-debug
W=/tmp/cppcheck-gate; mkdir -p "$W" /tmp/wifi4
PLATFORM="-D_WIN32 -D_WIN64 -D_M_AMD64 -D__x86_64__ -D__clang__ -D__GNUC__=4 -D__has_cpp_attribute(x)=0 -D__has_builtin(x)=0 -D__has_attribute(x)=0 -D__has_feature(x)=0"
COMMON="--enable=warning,performance,portability --platform=win64 --inline-suppr --quiet -D_ERRCODE_DEFINED"
cd "$O" || exit 2
ninja -t compdb "$RULE" > "$W/compdb.json" 2> "$W/compdb.err" || { echo "compdb failed"; exit 2; }
T="$W/kernel-$TAG-$(basename "$F").txt"
cppcheck --project="$W/compdb.json" --file-filter="*/$F" $PLATFORM $COMMON -D__cdecl= > "$T" 2>&1
n=$(grep -E "$F:[0-9]+:[0-9]+: " "$T" | grep -vc ': note:')
errs=$(grep -c 'error:' "$T")
printf '%-50s findings in the file: %s, cppcheck errors anywhere: %s\n' "$F" "$n" "$errs"
if [ "$n" != "0" ] || [ "$errs" != "0" ]; then grep -E "$F:[0-9]+:[0-9]+: |error:" "$T" | grep -v ': note:' | cut -c1-220 | head -12; fi
cp "$T" "/tmp/wifi4/cppcheck-$TAG-$(basename "$F").txt"
if [ "${4:-}" = "--probe" ]; then
    P=/tmp/wifi4/probe-$TAG; mkdir -p "$P"; cp "$R/$F" "$P/probe.c"
    printf '\nstatic INT\nProbe(INT Taken)\n{\n    INT Value;\n\n    if (Taken)\n        Value = 1;\n    return Value + Taken;\n}\n' >> "$P/probe.c"
    LINE=$(wc -l < "$P/probe.c")
    FLAGS=$(python3 - "$W/compdb.json" "$F" <<'EOF'
import json, shlex, sys
entries = json.load(open(sys.argv[1]))
want = sys.argv[2]
cmd = next(e["command"] for e in entries if e["file"].endswith(want))
args = shlex.split(cmd)
keep = []
i = 0
while i < len(args):
    a = args[i]
    if a in ("-o", "-MF", "-MT", "-MQ"):
        i += 2; continue
    if a == "-isystem":
        keep += [a, args[i + 1]]; i += 2; continue
    if a.startswith(("-D", "-I", "-U")):
        keep.append(a); i += 1; continue
    i += 1
print(" ".join(shlex.quote(a) for a in keep))
EOF
)
    TP="$P/probe.txt"
    read -r -a ARGS <<< "$FLAGS"
    cppcheck $PLATFORM $COMMON -D__cdecl= "${ARGS[@]}" "$P/probe.c" > "$TP" 2>&1
    echo "probe: uninitvar findings at the probe's line $((LINE - 1)): $(grep -cE "probe\.c:$((LINE - 1)):[0-9]+: .*uninitvar" "$TP"); cppcheck errors: $(grep -c 'error:' "$TP")"
    cp "$TP" "/tmp/wifi4/cppcheck-$TAG-probe-$(basename "$F").txt"
fi
[ "$n" = "0" ] && [ "$errs" = "0" ]
