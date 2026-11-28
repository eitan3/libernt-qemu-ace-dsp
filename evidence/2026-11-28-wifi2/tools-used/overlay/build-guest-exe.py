#!/usr/bin/env python3
"""Compile and link a guest executable of the tree by the Debug amd64 build's own flags of a
template executable (its compile rule for the C flags, its link rule for the import libraries);
for targets that are not in the configured build graph (the rostests) and for the WIFI-2 helper.
usage: build-guest-exe.py <template-exe-target> <out exe> <extra include dir|-> <source>... [--lib <build-tree-relative .a>]...
The template's object is dropped from its link line and the sources' objects take its place."""
import os, shlex, subprocess, sys

ROOT = "<home>/Projects/LiberNT"
OUT = ROOT + "/output-Clang-amd64-debug"
args = sys.argv[1:]
template, target, incdir = args[0], args[1], args[2]
rest = args[3:]
libs = []
sources = []
i = 0
while i < len(rest):
    if rest[i] == "--lib":
        libs.append(rest[i + 1]); i += 2; continue
    sources.append(rest[i]); i += 1

def last_command(target):
    cmds = subprocess.run(["ninja", "-t", "commands", target], cwd=OUT, capture_output=True, text=True, check=True).stdout
    return [p.strip() for p in cmds.strip().split("\n")[-1].split("&&") if "clang" in p][0]

def compile_template(obj_target):
    parts = shlex.split(last_command(obj_target))
    out, i = [], 0
    while i < len(parts):
        a = parts[i]
        if a in ("-o", "-MF", "-MT"):
            i += 2; continue
        if a == "-c" or a.endswith(".obj") or a.endswith(".obj.d") or a.endswith(".o") or a.endswith(".c"):
            i += 1; continue
        out.append(a); i += 1
    return out

def link_template(exe_target):
    parts = shlex.split(last_command(exe_target))
    out, i = [], 0
    while i < len(parts):
        a = parts[i]
        if a == "-o":
            out += ["-o", target]; i += 2; continue
        if a.endswith(".obj") or (a.endswith(".exe") and a != target):
            i += 1; continue
        if a == "-Wl,--end-group":
            out += [os.path.join(OUT, lib) for lib in libs if os.path.exists(os.path.join(OUT, lib))]
        out.append(a); i += 1
    # the Wine test harness is an ANSI main(): the entry point follows when asked
    if os.environ.get("ENTRY"):
        out = [("-Wl,-entry," + os.environ["ENTRY"]) if a == "-Wl,-entry,wmainCRTStartup" else a for a in out]
    return out

# the template's compile rule: its object target of the same name
_b = os.path.basename(template)[:-4]
obj_rule = os.path.dirname(template) + "/CMakeFiles/" + _b + ".dir/" + _b + ".c.obj"
compile_args = compile_template(obj_rule)
if incdir != "-":
    compile_args += ["-I" + incdir]
compile_args += shlex.split(os.environ.get("EXTRA_CFLAGS", ""))
objdir = "/tmp/wifi2/obj/" + os.path.basename(target) + ".d"
os.makedirs(objdir, exist_ok=True)
rc, objects = 0, []
for src in sources:
    obj = os.path.join(objdir, os.path.basename(src) + ".o")
    r = subprocess.run(compile_args + ["-c", src, "-o", obj], cwd=OUT, capture_output=True, text=True)
    ok = r.returncode == 0
    warn = "warning:" in r.stderr
    print(("OK   " if ok else "FAIL ") + src + (" (%d warning lines)" % r.stderr.count("warning:") if warn else ""))
    if not ok or warn:
        print(r.stderr[:4000])
    rc |= r.returncode != 0
    if ok:
        objects.append(obj)
if rc == 0:
    link = link_template(template)
    # the objects go where the template's object was: after the output name
    k = link.index("-o") + 2
    link[k:k] = objects
    os.makedirs(os.path.dirname(target), exist_ok=True)
    r = subprocess.run(link, cwd=OUT, capture_output=True, text=True)
    sys.stderr.write(r.stderr[-6000:])
    print("link rc=%d" % r.returncode)
    rc = r.returncode
    if rc == 0:
        r = subprocess.run([OUT + "/host-tools/bin/pefixup", "--checksum", target], capture_output=True, text=True)
        sys.stderr.write(r.stderr)
        print("pefixup rc=%d" % r.returncode)
        rc |= r.returncode
        r = subprocess.run([os.path.expanduser("~/.local/opt/rosbe/llvm/bin/llvm-readobj"), "--coff-imports", target], capture_output=True, text=True)
        print("imports: " + ", ".join(l.strip().split("Name: ")[1] for l in r.stdout.splitlines() if "Name:" in l))
        print("sha256 " + subprocess.run(["sha256sum", target], capture_output=True, text=True).stdout.split()[0])
sys.exit(rc)
