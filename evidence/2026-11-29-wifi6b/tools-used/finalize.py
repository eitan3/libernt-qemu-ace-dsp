#!/usr/bin/env python3
"""wifi6b-finalize.py -- the last evidence steps: run 1's serial excerpts (the lines the README cites),
the README's pointer to both runs' excerpts, and the scrubbed copy of the collector."""
import re, subprocess, sys
E = "/home/megan/Projects/LiberNT-IntelDSP-plan/qemu-ace-dsp/evidence/2026-11-29-wifi6b"
W = "/tmp/wifi6b"

def norm(path):
    out = subprocess.run(["sed", "s/\x1b\\[[0-9;]*[A-Za-z]//g", path], capture_output=True, text=True, errors="replace").stdout
    return out.replace("\r", "").replace("\0", "")

keep = re.compile(r"DISCONNECT_REQUEST|SCAN_REQUEST|CONNECT_REQUEST|RESET_REQUEST|connect -> assoc-start|AP dropped the station|roaming completed|roaming started")
with open(E + "/vm/apitests/serial-excerpts-run1.txt", "w") as f:
    f.write("== run 1 (03:37-03:51 UTC): the lines the README cites (WlanAutoSwitch 2166-2167, WlanReconnectAfterLostRoam 2227-2228, WlanConnectionRecovery 2341-2342)\n")
    for line in norm(W + "/ev/apitests/serial.log").splitlines():
        if keep.search(line) and re.search(r"\[ (2166|2167|2227|2228|2341|2342)\.", line):
            f.write(line + "\n")

r = open(E + "/README.md").read()
r = r.replace("## The new log lines (vm/apitests/serial-excerpts.txt, the VM's own timestamps, 100 ns)",
              "## The new log lines (vm/apitests/serial-excerpts-run1.txt for the lines cited here, serial-excerpts.txt for run 2's; the VM's own timestamps, 100 ns)")
open(E + "/README.md", "w").write(r)

p = E + "/tools-used/collect-evidence.sh"
s = open(p).read().replace("/home/megan", "<home>").replace("CachyOS", "<host>")
open(p, "w").write(s)
print("done")
