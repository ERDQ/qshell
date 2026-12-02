#!/usr/bin/env bash
# kitty-colors.sh
hex="${HEX_COLOR: -6}"
[[ "$hex" =~ ^[0-9A-Fa-f]{6}$ ]] || exit 0
r=$((16#${hex:0:2})); g=$((16#${hex:2:2})); b=$((16#${hex:4:2}))
# 1) darker version of the accent
r=$((r * DIM / 100)); g=$((g * DIM / 100)); b=$((b * DIM / 100))
# 2) never brighter than MAXLUM (perceived luma)
y=$(( (r * 299 + g * 587 + b * 114) / 1000 ))
if [ "$y" -gt "$MAXLUM" ] && [ "$y" -gt 0 ]; then r=$((r * MAXLUM / y)); g=$((g * MAXLUM / y)); b=$((b * MAXLUM / y)); y=$MAXLUM; fi
dark=$(printf "%02x%02x%02x" "$r" "$g" "$b")
if [ "$y" -lt 125 ]; then fg=ffffff; else fg=000000; fi
mkdir -p "$HOME/.config/kitty"
conf="$HOME/.config/kitty/qs-wallpaper-theme.conf"
{
  printf "foreground #%s\nbackground #%s\ncursor #%s\n" "$fg" "$dark" "$fg"
  for i in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    case $i in 1|9) c=ff0000;; *) c=$fg;; esac
    printf "color%s #%s\n" "$i" "$c"
  done
} > "$conf"
for sock in /tmp/qs-kitty-*; do
  [ -S "$sock" ] && [ -O "$sock" ] || continue
  kitten @ --to="unix:$sock" set-colors --all --configured "$conf" 2>/dev/null &
done
wait
