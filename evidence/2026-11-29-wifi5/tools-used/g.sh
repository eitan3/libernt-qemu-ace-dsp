#!/bin/bash
# g.sh PATTERN DIR [MAX] : recursive grep (case-sensitive) over C/H/asm files, first MAX lines
P="$1"; D="$2"; M="${3:-30}"
grep -rnI --include='*.c' --include='*.h' --include='*.S' --include='*.asm' --include='*.s' -- "$P" "$D" 2>/dev/null | head -n "$M"
