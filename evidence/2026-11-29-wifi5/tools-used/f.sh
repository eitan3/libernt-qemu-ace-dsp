#!/bin/bash
# f.sh NAMEPART DIR : find files whose name contains NAMEPART under DIR
find "$2" -type f -name "*$1*" 2>/dev/null | head -n 20
