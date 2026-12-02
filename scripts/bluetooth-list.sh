#!/usr/bin/env bash
# bluetooth-list.sh
out=$(bluetoothctl devices Paired 2>/dev/null | grep '^Device')
[ -n "$out" ] || out=$(bluetoothctl paired-devices 2>/dev/null | grep '^Device')
printf '%s\n' "$out" | while read -r _ mac name; do
  [ -n "$mac" ] || continue
  info=$(bluetoothctl info "$mac" 2>/dev/null)
  c=$(printf '%s\n' "$info" | awk '/^[[:space:]]*Connected:/{print $2; exit}')
  i=$(printf '%s\n' "$info" | awk -F': ' '/^[[:space:]]*Icon:/{print $2; exit}')
  b=$(printf '%s\n' "$info" | sed -n 's/.*Battery Percentage:.*(\([0-9]*\)).*/\1/p' | head -n1)
  printf '%s|%s|%s|%s|%s\n' "$mac" "$name" "${c:-no}" "$i" "$b"
done
