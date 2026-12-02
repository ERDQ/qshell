#!/usr/bin/env bash
# wallpaper-send.sh
# ---- Workshop wallpapers are drawn by the wallpaper app (main.cpp): Quickshell only sends the request ----
# ~/.cache/qs_wallpaper_request : line 1 = workshop folder to apply (or "@clear" = Quickshell draws the wallpaper itself now)
# The app polls this file; it is written atomically so a half written file is never read.
req="$HOME/.cache/qs_wallpaper_request"; mkdir -p "$HOME/.cache"
tmp="$req.tmp.$$"
printf '%s\n' "$WP_TARGET" > "$tmp" && mv -f "$tmp" "$req"
[ "$WP_TARGET" = "@clear" ] || printf '%s\n' "$WP_TARGET" > "$HOME/.cache/qs_wallpaper_current"
if [ -p "$HOME/.cache/wallpaper-engine-studio.ctl" ]; then echo RUNNING; else echo OFFLINE; fi
