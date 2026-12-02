#!/usr/bin/env bash
# system-stats.sh
# ---- CPU / RAM / temperature / frequency (control center, System tab, desktop gauges): polled every 2 s ----
# Prints 4 lines: cpu counters, "memTotal memAvailable" (kB), temperature (C), average frequency (kHz).
# Everything is read with bash builtins (`read`), so a tick starts ONE process instead of ~25 (cat / awk / subshells).
read -r cpu < /proc/stat; echo "$cpu"
mt=0; ma=0
while read -r k v _; do
  case $k in MemTotal:) mt=$v;; MemAvailable:) ma=$v; break;; esac
done < /proc/meminfo
echo "$mt $ma"
t=""
for want in k10temp coretemp zenpower cpu_thermal acpitz; do
  for h in /sys/class/hwmon/hwmon*; do
    n=""; { read -r n < "$h/name"; } 2>/dev/null
    [ "$n" = "$want" ] || continue
    v=""; { read -r v < "$h/temp1_input"; } 2>/dev/null
    if [ -n "$v" ]; then t=$((v / 1000)); break 2; fi
  done
done
echo "$t"
s=0; c=0
for f in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq; do
  [ -r "$f" ] || continue
  v=""; { read -r v < "$f"; } 2>/dev/null
  if [ -n "$v" ]; then s=$((s + v)); c=$((c + 1)); fi
done
if [ "$c" -gt 0 ]; then echo $((s / c)); else echo ""; fi
