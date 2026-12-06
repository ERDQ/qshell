#!/usr/bin/env bash
# gamemode-check.sh - used by services/GameModeService.qml
# Prints "<games> <onScreen>":
#   games    = how many processes gamemoded has registered right now
#   onScreen = 1 if a window on a visible workspace (any monitor, special workspace too) belongs to one of them
#              (the window's own process or one of its parents is registered: wine/proton children count too)
out=$(gdbus call --session -d com.feralinteractive.GameMode -o /com/feralinteractive/GameMode \
      -m com.feralinteractive.GameMode.ListGames 2>/dev/null)
mapfile -t games < <(grep -oE '[0-9]+, objectpath' <<<"$out" | grep -oE '^[0-9]+')
n=${#games[@]}
if [ "$n" -eq 0 ]; then echo "0 0"; exit 0; fi
declare -A reg
for p in "${games[@]}"; do reg[$p]=1; done

ws=$(hyprctl -j monitors 2>/dev/null | jq -c '[.[] | .activeWorkspace.id, (.specialWorkspace.id // 0)] | map(select(. != 0))')
[ -z "$ws" ] && ws='[]'
pids=$(hyprctl -j clients 2>/dev/null | jq -r --argjson ws "$ws" \
      '.[] | select(.mapped and (.hidden | not)) | select(.workspace.id as $w | $ws | index($w)) | .pid')

on=0
for p in $pids; do
    q=$p; i=0
    while [ -n "$q" ] && [ "$q" -gt 1 ] && [ $i -lt 40 ]; do
        if [ -n "${reg[$q]}" ]; then on=1; break 2; fi
        q=$(awk '/^PPid:/ { print $2; exit }' "/proc/$q/status" 2>/dev/null)
        i=$((i + 1))
    done
done
echo "$n $on"
