#!/usr/bin/env bash
# wallpaper-awww.sh
# ---- Image wallpapers are drawn by awww (the renamed swww): a tiny daemon, about 2.5 MB of memory ----
# Env: AWWW_IMG (path), AWWW_TYPE (transition type, "none" = instant), AWWW_DUR (seconds).
# Starts awww-daemon when it is not running. Prints MISSING / FAILED so the shell can tell the user.
img="$AWWW_IMG"
[ -f "$img" ] || exit 0
bin=awww; command -v awww >/dev/null 2>&1 || bin=swww
command -v "$bin" >/dev/null 2>&1 || { echo MISSING; exit 0; }
if ! "$bin" query >/dev/null 2>&1; then
  setsid -f "${bin}-daemon" >/dev/null 2>&1 </dev/null
  for i in $(seq 1 40); do "$bin" query >/dev/null 2>&1 && break; sleep 0.1; done
fi
"$bin" img "$img" --resize crop --transition-type "${AWWW_TYPE:-grow}" --transition-duration "${AWWW_DUR:-0.9}" --transition-fps 60 --transition-bezier .22,1,.36,1 2>&1 || echo FAILED
