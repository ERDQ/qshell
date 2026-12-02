#!/usr/bin/env bash
# update-check.sh
chk='command -v checkupdates >/dev/null 2>&1 || { echo NA; exit 0; }; checkupdates 2>/dev/null | wc -l'
t="$SRV_TARGET"
if [ -z "$t" ] || [ "$t" = "local" ]; then
  n=$(sh -c "$chk" 2>/dev/null)
else
  n=$(printf '%s\n' "$chk" | ssh -o BatchMode=yes -o ConnectTimeout=4 "$t" sh -s 2>/dev/null)
fi
echo "${n:-ERR}" | tr -d ' '
