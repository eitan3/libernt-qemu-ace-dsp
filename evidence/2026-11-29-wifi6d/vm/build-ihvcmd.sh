#!/bin/bash
# build-ihvcmd.sh -- the guest helper from the tree's own compile flags, as tools-used/build-apitest.sh
# (the 6c round's recipe) compiles one apitest unit.  Output: /tmp/wifi6d/ihvcmd.exe
set -u
R=<home>/Projects/LiberNT
O=$R/output-Clang-amd64-debug
CC=<home>/.local/opt/rosbe/llvm/bin/clang
LD=<home>/.local/opt/rosbe/llvm/bin/ld.lld
LOG=/tmp/wifi6d/build-ihvcmd.log
OUT=/tmp/wifi6d/ihvcmd-obj; rm -rf "$OUT"; mkdir -p "$OUT"
DEFS=$(grep -m1 '^  DEFINES = ' "$O/build.ninja" | sed 's/^  DEFINES = //')
DEFS="$DEFS -D_FORCENAMELESSUNION -D_FORCENAMELESSSTRUCT -DCONST_VTABLE= -D_DLL -D__USE_CRTIMP -D_CRT_DECLARE_NONSTDC_NAMES=1 -D_CRT_NONSTDC_NO_DEPRECATE"
FLAGS=$(grep -m1 '^  FLAGS = -std=gnu99' "$O/build.ninja" | sed 's/^  FLAGS = //')
INC="-I$R/modules/rostests/apitests/include"
for d in sdk/include sdk/include/crt sdk/include/ddk sdk/include/ndk sdk/include/psdk sdk/include/reactos sdk/include/reactos/libs sdk/include/vcruntime sdk/include/pseh sdk/lib/pseh/include; do
    INC="$INC -I$R/$d"
done
for d in sdk/include sdk/include/psdk sdk/include/ddk; do INC="$INC -I$O/$d"; done
rc=0
: > "$LOG"
eval "\"$CC\" --target=x86_64-w64-mingw32 $DEFS -isystem <home>/.local/opt/rosbe/llvm/lib/clang/24/include $INC $FLAGS -g0 -c /tmp/wifi6d/ihvcmd.c -o \"$OUT/ihvcmd.o\"" >> "$LOG" 2>&1 || rc=1
lib() { ls "$O/dll/win32/$1"/CMakeFiles/*.dir/*.a 2>/dev/null | grep -v _thunks | grep -v _shared | head -1; }
thu() { ls "$O/dll/win32/$1"/CMakeFiles/*.dir/*_thunks.a 2>/dev/null | head -1; }
LIBS="$O/amd64-cxx-runtime/lib/windows/libclang_rt.builtins-x86_64.a $O/sdk/lib/pseh/libpseh.a $O/sdk/lib/vcruntime/libloadconfig.a $O/sdk/lib/vcruntime/libsetjmp.a $(lib wlanapi) $(lib setupapi) $(lib newdev) $O/sdk/lib/crt/libmsvcrtex.a $(lib msvcrt) $(lib kernel32) $(lib ntdll) $O/sdk/lib/crt/libmsvcrtex.a $(lib msvcrt) $O/sdk/lib/crt/CMakeFiles/oldnames.dir/oldnames.a $(thu msvcrt) $(thu kernel32) $O/sdk/lib/pseh/libpseh.a $O/amd64-cxx-runtime/lib/windows/libclang_rt.builtins-x86_64.a $(thu wlanapi) $(thu setupapi) $(thu newdev)"
echo "== link" >> "$LOG"
"$CC" --target=x86_64-w64-mingw32 -nostdlib -fuse-ld=lld --ld-path="$LD" -Wl,--enable-auto-image-base,--disable-auto-import -Wl,--disable-stdcall-fixup,--gc-sections -Wl,--allow-multiple-definition -Wl,--subsystem,console:10.00 -Wl,-entry,mainCRTStartup -Wl,--major-image-version,10 -Wl,--minor-image-version,00 -Wl,--major-os-version,10 -Wl,--minor-os-version,00 -o /tmp/wifi6d/ihvcmd.exe "$OUT"/*.o $LIBS >> "$LOG" 2>&1 || rc=1
[ $rc -eq 0 ] && "$O/host-tools/bin/pefixup" --checksum /tmp/wifi6d/ihvcmd.exe >> "$LOG" 2>&1
echo "rc=$rc warnings: $(grep -c 'warning:' "$LOG") errors: $(grep -c 'error:' "$LOG")"
grep 'warning:\|error:' "$LOG" | head -10
[ -f /tmp/wifi6d/ihvcmd.exe ] && ls -la /tmp/wifi6d/ihvcmd.exe
exit $rc
