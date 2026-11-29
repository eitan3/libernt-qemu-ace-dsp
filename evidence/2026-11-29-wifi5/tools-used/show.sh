#!/bin/bash
# show.sh FILE START END : numbered lines
F="$1"; S="$2"; E="$3"
awk -v s="$S" -v e="$E" 'NR>=s && NR<=e {printf "%d: %s\n", NR, $0}' "$F"
