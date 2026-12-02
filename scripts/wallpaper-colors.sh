#!/usr/bin/env bash
# wallpaper-colors.sh
# Wallpaper colors with matugen (Material You). Runs when a wallpaper is applied (Core.qml > Core13WallpaperPickerBackend) and when the scheme type changes.
# Writes ~/.cache/qs_matugen.json (flat palette: primary, surface, ...) and ~/.cache/qs_theme_accent (= primary, watched by the shell).
# Env: TARGET_FILE, MG_MODE (dark/light), MG_SCHEME (scheme-*), MG_TEMPLATES (1 = also render ~/.config/matugen/config.toml)
d="${XDG_RUNTIME_DIR:-$HOME/.cache}/qs-shell"; mkdir -p -m 700 "$d"
exec >>"$d/wallpaper.log" 2>&1
echo "--- $(date +%T) $TARGET_FILE"
f="$TARGET_FILE"; [ -f "$f" ] || { echo 'file not found'; exit 0; }
mkdir -p "$HOME/.cache"; printf '%s\n' "$f" > "$HOME/.cache/qs_wallpaper_current"
src="$f"
case "${f,,}" in *.mp4) src="$d/wp_frame.jpg"; ffmpeg -v error -y -ss 1 -i "$f" -frames:v 1 "$src" || ffmpeg -v error -y -i "$f" -frames:v 1 "$src";; esac
if ! command -v matugen >/dev/null 2>&1; then
  echo 'matugen missing'
  notify-send -a Wallpaper "matugen not found" "Wallpaper colors need matugen (Arch: pacman -S matugen)" 2>/dev/null
  exit 0
fi
mode="${MG_MODE:-dark}"; scheme="${MG_SCHEME:-scheme-tonal-spot}"
# matugen 4.x asks which source color to use when an image has several and there is no terminal: --prefer avoids that
out=$(matugen image "$src" --mode "$mode" --type "$scheme" --prefer saturation --json hex --dry-run </dev/null 2>"$d/matugen.err") || { echo 'matugen failed:'; cat "$d/matugen.err"; exit 0; }
pal=$(printf '%s' "$out" | jq -c --arg m "$mode" '.colors as $c | if ($c | has($m)) and (($c[$m] | type) == "object") then $c[$m] else ($c | with_entries(.value |= ((if type == "object" then (.[$m] // .default) else . end) | if type == "object" then .color else . end))) end' 2>/dev/null)
[ -n "$pal" ] || { echo 'could not read the matugen palette'; exit 0; }
hex=$(printf '%s' "$pal" | jq -r '.primary // empty' 2>/dev/null)
[[ "$hex" =~ ^#[0-9A-Fa-f]{6}$ ]] || { echo "bad primary color: $hex"; exit 0; }
hex="${hex,,}"; echo "primary: $hex ($scheme, $mode)"
# palette first (the shell reads it for the lock screen etc.), then the accent file the shell is watching
printf '%s\n' "$pal" > "$HOME/.cache/qs_matugen.json.tmp" && mv -f "$HOME/.cache/qs_matugen.json.tmp" "$HOME/.cache/qs_matugen.json"
printf '%s\n' "$hex" > "$HOME/.cache/qs_theme_accent"
# optional: let matugen render the templates of ~/.config/matugen/config.toml (kitty, gtk, waybar, ...)
if [ "$MG_TEMPLATES" = 1 ] && [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/matugen/config.toml" ]; then
  matugen image "$src" --mode "$mode" --type "$scheme" --prefer saturation --quiet </dev/null || echo 'matugen templates failed'
fi
