#!/bin/bash
# wifi6b-disc-mutations.sh -- the mutation rows of the held DISCONNECT_REQUEST state machine
# (iwldisc.h): each mutant is a copy of the header with one logic change; the host test
# t_disc.c is compiled against it and must fail (killed) or passes (survives).
set -u
R=<home>/Projects/LiberNT
I=$R/drivers/network/dd/iwlbe
T=$R/submodules/host-tests/iwlbe/t_disc.c
M=/tmp/wifi6b/mut; mkdir -p $M
cc=$(command -v cc || command -v gcc)
rows=(
  "m1|not associated -> PENDING instead of INVALID_STATE|s/return IWL_DISC_INVALID_STATE;/Disc->Request = Request; Disc->Pending = 1; return IWL_DISC_PENDING;/"
  "m2|the watchdog never fires (timeout ignored)|s/Now - Disc->Queued < Timeout/1/"
  "m3|the indication hands the request back but keeps it held|/^IwlDiscIndicated(/,/^}/ s/Disc->Pending = 0;/Disc->Pending = 1;/"
  "m4|a superseded request is dropped, not handed back|s/\*Superseded = Disc->Request;/*Superseded = 0;/"
  "m5|the watchdog completes one tick early|s/Now - Disc->Queued < Timeout/Now - Disc->Queued <= Timeout/"
)
printf '%-4s %-58s %s\n' "mut" "change" "verdict"
for row in "${rows[@]}"; do
  id=${row%%|*}; rest=${row#*|}; what=${rest%%|*}; sedexpr=${rest#*|}
  d=$M/$id; mkdir -p $d
  sed "$sedexpr" $I/iwldisc.h > $d/iwldisc.h
  if cmp -s $d/iwldisc.h $I/iwldisc.h; then printf '%-4s %-58s %s\n' "$id" "$what" "!! the sed changed nothing"; continue; fi
  $cc -Wall -Wextra -I$d -o $d/t_disc $T 2> $d/build.err || { printf '%-4s %-58s %s\n' "$id" "$what" "!! does not compile: $(head -c 120 $d/build.err)"; continue; }
  (cd $d && ./t_disc > out.txt 2>&1); rc=$?
  if [ $rc -eq 0 ]; then v="SURVIVES"; else v="killed: $(grep -ao 't_disc.c:[0-9]*: [A-Za-z_]*' $d/out.txt | head -1)"; fi
  printf '%-4s %-58s %s\n' "$id" "$what" "$v"
done
