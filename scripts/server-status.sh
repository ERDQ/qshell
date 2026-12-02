#!/usr/bin/env bash
# server-status.sh
host="$SRV_HOST"; target="$SRV_TARGET"
lfmt='{{.Names}}|{{.State}}|{{.Status}}|{{.Image}}'
rs="echo @@LIST@@; podman ps -a --format '$lfmt' 2>&1; echo @@RC@@\$?"
ts='t=; for w in k10temp coretemp zenpower cpu_thermal acpitz; do for h in /sys/class/hwmon/hwmon*; do [ "$(cat $h/name 2>/dev/null)" = "$w" ] || continue; v=$(cat $h/temp1_input 2>/dev/null); [ -n "$v" ] && { t=$((v/1000)); break 2; }; done; done; echo @@TEMP@@$t; read l _ < /proc/loadavg; echo @@LOAD@@$l; echo @@NPROC@@$(nproc)'
rs="$rs; $ts"
if [ "$target" = "local" ]; then
  echo "PING=local"; echo "---"
  sh -c "$rs" 2>&1
  exit 0
fi
out=$(ping -c1 -W2 "$host" 2>/dev/null)
if [ $? -eq 0 ]; then
  t=${out#*time=}; ms=${t%% *}
  case "$ms" in ''|*[!0-9.]*) ms=ok;; esac
  echo "PING=$ms"
elif timeout 3 bash -c "exec 3<>/dev/tcp/$host/22" 2>/dev/null; then
  echo "PING=ok"
else
  echo "PING=down"; echo "---"; exit 0
fi
echo "---"
printf '%s\n' "$rs" | ssh -o BatchMode=yes -o ConnectTimeout=4 -o ServerAliveInterval=3 "$target" sh -s 2>&1
