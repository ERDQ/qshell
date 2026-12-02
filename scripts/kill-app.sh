#!/usr/bin/env bash
# kill-app.sh
n="$KILL_NAME"
[ ${#n} -ge 2 ] || { echo short; exit 0; }
if killall -9 -- "$n" 2>/dev/null; then echo killall; exit 0; fi
e=$(printf '%s' "$n" | sed 's#[][\.*^$+?(){}|\\]#\\&#g')
if pkill -9 -- "$e" 2>/dev/null; then echo pkill; else echo none; fi
