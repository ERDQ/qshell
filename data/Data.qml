pragma Singleton
import QtQuick
import Quickshell

// =========================================================================
//  Data.qml - the shell's constant data, one singleton (use it as `Data.<name>`).
//    Scripts  shell scripts that the Process objects run
//    Presets  colour presets, keyboard modes, animation / effect tables
//    Strings  day / month names, labels, tab and tile models, shell notifications
// =========================================================================
Singleton {
    id: root

    // #####################################################################
    // #  Scripts
    // #####################################################################
    readonly property string kittyScript: [
        'hex="${HEX_COLOR: -6}"',
        '[[ "$hex" =~ ^[0-9A-Fa-f]{6}$ ]] || exit 0',
        'r=$((16#${hex:0:2})); g=$((16#${hex:2:2})); b=$((16#${hex:4:2}))',
        '# 1) darker version of the accent',
        'r=$((r * DIM / 100)); g=$((g * DIM / 100)); b=$((b * DIM / 100))',
        '# 2) never brighter than MAXLUM (perceived luma)',
        'y=$(( (r * 299 + g * 587 + b * 114) / 1000 ))',
        'if [ "$y" -gt "$MAXLUM" ] && [ "$y" -gt 0 ]; then r=$((r * MAXLUM / y)); g=$((g * MAXLUM / y)); b=$((b * MAXLUM / y)); y=$MAXLUM; fi',
        'dark=$(printf "%02x%02x%02x" "$r" "$g" "$b")',
        'if [ "$y" -lt 125 ]; then fg=ffffff; else fg=000000; fi',
        'mkdir -p "$HOME/.config/kitty"',
        'conf="$HOME/.config/kitty/qs-wallpaper-theme.conf"',
        '{',
        '  printf "foreground #%s\\nbackground #%s\\ncursor #%s\\n" "$fg" "$dark" "$fg"',
        '  for i in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do',
        '    case $i in 1|9) c=ff0000;; *) c=$fg;; esac',
        '    printf "color%s #%s\\n" "$i" "$c"',
        '  done',
        '} > "$conf"',
        'for sock in /tmp/qs-kitty-*; do',
        '  [ -S "$sock" ] && [ -O "$sock" ] || continue',   // /tmp is shared: only your own kitty
        '  kitten @ --to="unix:$sock" set-colors --all --configured "$conf" 2>/dev/null &',
        'done',
        'wait'
    ].join("\n")


    // Wallpaper colors with matugen (Material You). Runs when a wallpaper is applied (Core.qml > Core13WallpaperPickerBackend) and when the scheme type changes.
    // Writes ~/.cache/qs_matugen.json (flat palette: primary, surface, ...) and ~/.cache/qs_theme_accent (= primary, watched by the shell).
    // Env: TARGET_FILE, MG_MODE (dark/light), MG_SCHEME (scheme-*), MG_TEMPLATES (1 = also render ~/.config/matugen/config.toml)
    readonly property string wpColorScript: [
        'd="${XDG_RUNTIME_DIR:-$HOME/.cache}/qs-shell"; mkdir -p -m 700 "$d"',
        'exec >>"$d/wallpaper.log" 2>&1',
        'echo "--- $(date +%T) $TARGET_FILE"',
        'f="$TARGET_FILE"; [ -f "$f" ] || { echo \'file not found\'; exit 0; }',
        'mkdir -p "$HOME/.cache"; printf \'%s\\n\' "$f" > "$HOME/.cache/qs_wallpaper_current"',
        'src="$f"',
        'case "${f,,}" in *.mp4) src="$d/wp_frame.jpg"; ffmpeg -v error -y -ss 1 -i "$f" -frames:v 1 "$src" || ffmpeg -v error -y -i "$f" -frames:v 1 "$src";; esac',
        'if ! command -v matugen >/dev/null 2>&1; then',
        '  echo \'matugen missing\'',
        '  notify-send -a Wallpaper "matugen not found" "Wallpaper colors need matugen (Arch: pacman -S matugen)" 2>/dev/null',
        '  exit 0',
        'fi',
        'mode="${MG_MODE:-dark}"; scheme="${MG_SCHEME:-scheme-tonal-spot}"',
        '# matugen 4.x asks which source color to use when an image has several and there is no terminal: --prefer avoids that',
        'out=$(matugen image "$src" --mode "$mode" --type "$scheme" --prefer saturation --json hex --dry-run </dev/null 2>"$d/matugen.err") || { echo \'matugen failed:\'; cat "$d/matugen.err"; exit 0; }',
        'pal=$(printf \'%s\' "$out" | jq -c --arg m "$mode" \'.colors as $c | if ($c | has($m)) and (($c[$m] | type) == "object") then $c[$m] else ($c | with_entries(.value |= ((if type == "object" then (.[$m] // .default) else . end) | if type == "object" then .color else . end))) end\' 2>/dev/null)',
        '[ -n "$pal" ] || { echo \'could not read the matugen palette\'; exit 0; }',
        'hex=$(printf \'%s\' "$pal" | jq -r \'.primary // empty\' 2>/dev/null)',
        '[[ "$hex" =~ ^#[0-9A-Fa-f]{6}$ ]] || { echo "bad primary color: $hex"; exit 0; }',
        'hex="${hex,,}"; echo "primary: $hex ($scheme, $mode)"',
        '# palette first (the shell reads it for the lock screen etc.), then the accent file the shell is watching',
        'printf \'%s\\n\' "$pal" > "$HOME/.cache/qs_matugen.json.tmp" && mv -f "$HOME/.cache/qs_matugen.json.tmp" "$HOME/.cache/qs_matugen.json"',
        'printf \'%s\\n\' "$hex" > "$HOME/.cache/qs_theme_accent"',
        '# optional: let matugen render the templates of ~/.config/matugen/config.toml (kitty, gtk, waybar, ...)',
        'if [ "$MG_TEMPLATES" = 1 ] && [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/matugen/config.toml" ]; then',
        '  matugen image "$src" --mode "$mode" --type "$scheme" --prefer saturation --quiet </dev/null || echo \'matugen templates failed\'',
        'fi'
    ].join("\n")


    readonly property string cmdRunScript: [
        // "> command": a program that has a desktop entry without Terminal=true is a GUI app and starts as before;
        // everything else opens in kitty (no need to type "kitty -e") in an interactive zsh, so your aliases and functions work. The window stays open only if the command failed. (This little launcher script itself stays bash on purpose.)
        "w=$(printf '%s' \"$QS_CMD\" | awk '{print $1}')",
        "gui=0",
        "case \"$w\" in *[!A-Za-z0-9_.+-]*|\"\") ;; *)",
        "  if grep -lEs \"^Exec=([^ ]*/)?$w( |$)\" \"$HOME\"/.local/share/applications/*.desktop /usr/share/applications/*.desktop /var/lib/flatpak/exports/share/applications/*.desktop 2>/dev/null | xargs -r grep -LiE '^Terminal=true' 2>/dev/null | grep -q .; then gui=1; fi ;;",
        "esac",
        "if [ $gui -eq 0 ]; then",
        "  setsid kitty -e zsh -ic 'eval \"$QS_CMD\"; s=$?; if [ $s -ne 0 ]; then printf \"\\n[exit %s] press any key\" \"$s\"; read -rs -k 1; fi' >/dev/null 2>&1 </dev/null &",
        "  exit 0",
        "fi",
        "f=$(mktemp)",
        "setsid -w zsh -c \"$QS_CMD\" >\"$f\" 2>&1 </dev/null &",
        "pid=$!",
        "for i in $(seq 1 15); do kill -0 $pid 2>/dev/null || break; sleep 0.1; done",
        "if kill -0 $pid 2>/dev/null; then rm -f \"$f\"; exit 0; fi",
        "head -c 600 \"$f\"; rm -f \"$f\""
    ].join("\n")


    readonly property string killScript: [
        "n=\"$KILL_NAME\"",
        "[ ${#n} -ge 2 ] || { echo short; exit 0; }",
        "if killall -9 -- \"$n\" 2>/dev/null; then echo killall; exit 0; fi",
        "e=$(printf '%s' \"$n\" | sed 's#[][\\.*^$+?(){}|\\\\]#\\\\&#g')",
        "if pkill -9 -- \"$e\" 2>/dev/null; then echo pkill; else echo none; fi"
    ].join("\n")


    readonly property string srvScript: [
        "host=\"$SRV_HOST\"; target=\"$SRV_TARGET\"",
        "lfmt='{{.Names}}|{{.State}}|{{.Status}}|{{.Image}}'",
        "rs=\"echo @@LIST@@; podman ps -a --format '$lfmt' 2>&1; echo @@RC@@\\$?\"",
        "ts='t=; for w in k10temp coretemp zenpower cpu_thermal acpitz; do for h in /sys/class/hwmon/hwmon*; do [ \"$(cat $h/name 2>/dev/null)\" = \"$w\" ] || continue; v=$(cat $h/temp1_input 2>/dev/null); [ -n \"$v\" ] && { t=$((v/1000)); break 2; }; done; done; echo @@TEMP@@$t; read l _ < /proc/loadavg; echo @@LOAD@@$l; echo @@NPROC@@$(nproc)'",
        "rs=\"$rs; $ts\"",
        "if [ \"$target\" = \"local\" ]; then",
        "  echo \"PING=local\"; echo \"---\"",
        "  sh -c \"$rs\" 2>&1",
        "  exit 0",
        "fi",
        "out=$(ping -c1 -W2 \"$host\" 2>/dev/null)",
        "if [ $? -eq 0 ]; then",
        "  t=${out#*time=}; ms=${t%% *}",
        "  case \"$ms\" in ''|*[!0-9.]*) ms=ok;; esac",
        "  echo \"PING=$ms\"",
        "elif timeout 3 bash -c \"exec 3<>/dev/tcp/$host/22\" 2>/dev/null; then",
        "  echo \"PING=ok\"",
        "else",
        "  echo \"PING=down\"; echo \"---\"; exit 0",
        "fi",
        "echo \"---\"",
        "printf '%s\\n' \"$rs\" | ssh -o BatchMode=yes -o ConnectTimeout=4 -o ServerAliveInterval=3 \"$target\" sh -s 2>&1"
    ].join("\n")

    readonly property string updCheckScript: [
        "chk='command -v checkupdates >/dev/null 2>&1 || { echo NA; exit 0; }; checkupdates 2>/dev/null | wc -l'",
        "t=\"$SRV_TARGET\"",
        "if [ -z \"$t\" ] || [ \"$t\" = \"local\" ]; then",
        "  n=$(sh -c \"$chk\" 2>/dev/null)",
        "else",
        "  n=$(printf '%s\\n' \"$chk\" | ssh -o BatchMode=yes -o ConnectTimeout=4 \"$t\" sh -s 2>/dev/null)",
        "fi",
        "echo \"${n:-ERR}\" | tr -d ' '"
    ].join("\n")

    readonly property string updRunScript: [
        "t=\"$SRV_TARGET\"",
        "if [ -z \"$t\" ] || [ \"$t\" = \"local\" ]; then",
        "  label=\"this machine\"",
        "  out=$(sudo -n pacman -Syu --noconfirm 2>&1); rc=$?",
        "else",
        "  label=\"$t\"",
        "  out=$(ssh -o BatchMode=yes -o ConnectTimeout=8 -o ServerAliveInterval=15 \"$t\" \"sudo -n pacman -Syu --noconfirm\" 2>&1); rc=$?",
        "fi",
        "if [ $rc -eq 0 ]; then",
        "  notify-send -a Pacman \"System updated\" \"$label: pacman -Syu finished successfully\"",
        "elif printf '%s' \"$out\" | grep -qi \"password is required\\|a terminal is required\"; then",
        "  notify-send -a Pacman -u critical \"Update needs sudo rights\" \"$label: allow passwordless sudo for /usr/bin/pacman (sudoers.d)\"",
        "else",
        "  notify-send -a Pacman -u critical \"Update failed\" \"$label: $(printf '%s' \"$out\" | tail -n1 | cut -c1-120)\"",
        "fi"
    ].join("\n")


    readonly property string wpScanScript: [
        "# Wallpaper scan: ONLY the chosen folder (images, mp4; chosen with w/ in the launcher) + Steam workshop (431960, sub folders only).",
        "# Output: 4 lines per item -> target / preview / title / source",
        "TD=\"$HOME/.cache/qs-wp-thumbs\"; mkdir -p \"$TD\"",
        "IM=$(command -v magick || command -v convert)",
        "FF=$(command -v ffmpeg)",
        "WS=\"$HOME/.local/share/Steam/steamapps/workshop/content/431960\"",
        "LIST=$(mktemp) || exit 1",
        "trap 'rm -f \"$LIST\" \"$LIST\".*' EXIT",
        "",
        "scan_dir() {  # $1 = dir, $2 = source label  (gif is NOT applied as a wallpaper, so it is not listed here)",
        "  [ -d \"$1\" ] || return 0",
        "  find \"$1\" -maxdepth 1 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.bmp' -o -iname '*.mp4' \\) -printf '%T@\\t%p\\n' 2>/dev/null |",
        "  while IFS=$'\\t' read -r m f; do",
        "    b=${f##*/}",
        "    printf '%s\\t%s\\t%s\\t%s\\t%s\\n' \"$m\" \"$f\" \"$f\" \"${b%.*}\" \"$2\"",
        "  done >> \"$LIST\"",
        "}",
        "",
        "scan_dir \"$WP_DIR\" \"Folder\"",
        "",
        "# Steam workshop: one item per sub folder. The item itself is applied by the wallpaper app (only the folder path is sent),",
        "# the preview (gif / jpg / png) is only used for the picker card.",
        "if [ -d \"$WS\" ]; then",
        "  for d in \"$WS\"/*/; do",
        "    [ -d \"$d\" ] || continue",
        "    d=${d%/}",
        "    [ -f \"$d/project.json\" ] || continue",
        "    grep -qi '\"type\"[[:space:]]*:[[:space:]]*\"application\"' \"$d/project.json\" 2>/dev/null && continue",
        "    m=$(stat -c %Y \"$d\" 2>/dev/null)",
        "    pv=\"\"",
        "    for n in preview.gif preview.jpg preview.jpeg preview.png preview.webp; do",
        "      [ -f \"$d/$n\" ] && { pv=\"$d/$n\"; break; }",
        "    done",
        "    [ -z \"$pv\" ] && pv=$(find \"$d\" -maxdepth 1 -type f \\( -iname '*.gif' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \\) | head -n1)",
        "    title=$(grep -m1 -o '\"title\"[[:space:]]*:[[:space:]]*\"[^\"]*\"' \"$d/project.json\" 2>/dev/null | sed 's/^\"title\"[[:space:]]*:[[:space:]]*\"//; s/\"$//')",
        "    [ -z \"$title\" ] && title=${d##*/}",
        "    printf '%s\\t%s\\t%s\\t%s\\t%s\\n' \"$m\" \"$d\" \"${pv:--}\" \"$title\" \"Workshop\" >> \"$LIST\"",
        "  done",
        "fi",
        "",
        "# newest first, drop duplicate targets",
        "sort -t$'\\t' -k1,1 -rn \"$LIST\" | awk -F'\\t' '!seen[$2]++' > \"$LIST.sorted\"",
        "",
        "# list of gif previews for the background enhancer (written atomically)",
        "cut -f3 \"$LIST.sorted\" | grep -i '\\.gif$' | sort -u > \"$HOME/.cache/qs-wp-gifs.tmp\" 2>/dev/null",
        "mv -f \"$HOME/.cache/qs-wp-gifs.tmp\" \"$HOME/.cache/qs-wp-gifs.txt\"",
        "",
        "# ---- preview thumbnails: ONE index file (~/.cache/qs-wp-thumbs/index.tsv: path <TAB> mtime <TAB> thumb) remembers what was already made.",
        "# A scan only looks the items up in it (no per-file processes) and makes thumbnails ONLY for items that are not in it yet (new files).",
        "IDX=\"$TD/index.tsv\"; GIDX=\"$TD/gifindex.tsv\"; touch \"$IDX\" \"$GIDX\"",
        "# forget index entries whose thumbnail file was deleted",
        "ls -1 \"$TD\" > \"$LIST.ls\"",
        "for X in \"$IDX\" \"$GIDX\"; do",
        "  awk -F'\\t' 'FILENAME==ARGV[1]{ex[$0]=1;next} ($3 in ex)' \"$LIST.ls\" \"$X\" > \"$X.new\" && mv -f \"$X.new\" \"$X\"",
        "done",
        "",
        "gen() {  # $1 = out, $2 = in, $3 = mtime, $4 = thumb name",
        "  case \"${2,,}\" in",
        "    *.mp4) [ -n \"$FF\" ] && { \"$FF\" -v error -y -ss 1 -i \"$2\" -frames:v 1 -vf 'scale=960:540:force_original_aspect_ratio=increase,crop=960:540' \"$1\" 2>/dev/null \\",
        "             || \"$FF\" -v error -y -i \"$2\" -frames:v 1 -vf 'scale=960:540:force_original_aspect_ratio=increase,crop=960:540' \"$1\" 2>/dev/null; } ;;",
        "    *) [ -n \"$IM\" ] && \"$IM\" \"${2}[0]\" -auto-orient -thumbnail 960x540^ -gravity center -extent 960x540 -quality 85 \"$1\" 2>/dev/null ;;",
        "  esac",
        "  [ -s \"$1\" ] && printf '%s\\t%s\\t%s\\n' \"$2\" \"$3\" \"$4\" >> \"$IDX\"",
        "}",
        "export -f gen; export IM FF IDX",
        "",
        "# items (not gif) that are not in the index yet",
        "awk -F'\\t' 'FILENAME==ARGV[1]{have[$1\"\\t\"$2]=1;next} { p=$3; lp=tolower(p); if (p==\"-\" || lp ~ /\\.(gif)$/) next; if (!((p \"\\t\" $1) in have)) print p \"\\t\" $1 }' \"$IDX\" \"$LIST.sorted\" > \"$LIST.need\"",
        "while IFS=$'\\t' read -r p m; do",
        "  k=$(printf '%s%s' \"$p\" \"$m\" | md5sum | cut -c1-20)",
        "  if [ -s \"$TD/$k.jpg\" ]; then printf '%s\\t%s\\t%s\\n' \"$p\" \"$m\" \"$k.jpg\" >> \"$IDX\"; continue; fi   # made by an older version: just remember it",
        "  printf '%s\\0%s\\0%s\\0%s\\0' \"$TD/$k.jpg\" \"$p\" \"$m\" \"$k.jpg\"",
        "done < \"$LIST.need\" | xargs -0 -r -n4 -P 6 bash -c 'gen \"$0\" \"$1\" \"$2\" \"$3\"'",
        "",
        "# mtimes of the gif previews (one stat call), then print 4 lines per item: target / preview / title / source",
        "cut -f3 \"$LIST.sorted\" | grep -i '\\.gif$' | sort -u | xargs -d '\\n' -r stat -c $'%n\\t%Y' 2>/dev/null > \"$LIST.gifm\"",
        "awk -F'\\t' -v td=\"$TD\" '",
        "  FILENAME==ARGV[1] { th[$1 \"\\t\" $2]=$3; next }",
        "  FILENAME==ARGV[2] { gth[$1 \"\\t\" $2]=$3; next }",
        "  FILENAME==ARGV[3] { gm[$1]=$2; next }",
        "  { m=$1; f=$2; p=$3; t=$4; s=$5; lp=tolower(p)",
        "    if (p == \"-\") pv = \"\"",
        "    else if (lp ~ /\\.gif$/) { g=gth[p \"\\t\" gm[p]]; pv = (g != \"\") ? td \"/\" g : p }   # the ffmpeg-enhanced copy when it already exists",
        "    else { g=th[p \"\\t\" m]; if (g != \"\") pv = td \"/\" g; else pv = (lp ~ /\\.(mp4)$/) ? \"\" : p }",
        "    print f; print pv; print t; print s }' \"$IDX\" \"$GIDX\" \"$LIST.gifm\" \"$LIST.sorted\""
    ].join("\n")

    // Small gif previews look blurry on the big picker cards: ffmpeg upscales + sharpens them once in the
    // background (cached) and the list is refreshed when new copies are ready.
    readonly property string wpEnhanceScript: [
        "# Makes small gif previews sharper: upscales them to the card size (lanczos) and sharpens a little,",
        "# once per gif. What was already done is remembered in ~/.cache/qs-wp-thumbs/gifindex.tsv (path <TAB> mtime <TAB> file), so a run",
        "# only touches NEW gifs. Prints how many new files were produced.",
        "TD=\"$HOME/.cache/qs-wp-thumbs\"; mkdir -p \"$TD\"",
        "FF=$(command -v ffmpeg); [ -n \"$FF\" ] || { echo 0; exit 0; }",
        "L=\"$HOME/.cache/qs-wp-gifs.txt\"; [ -s \"$L\" ] || { echo 0; exit 0; }",
        "GIDX=\"$TD/gifindex.tsv\"; touch \"$GIDX\"",
        "T=$(mktemp) || exit 1; trap 'rm -f \"$T\" \"$T\".*' EXIT",
        "export TD FF GIDX",
        "grep -v '^$' \"$L\" | xargs -d '\\n' -r stat -c $'%n\\t%Y' 2>/dev/null > \"$T.gm\"",
        "awk -F'\\t' 'FILENAME==ARGV[1]{have[$1 \"\\t\" $2]=1;next} !(($1 \"\\t\" $2) in have)' \"$GIDX\" \"$T.gm\" > \"$T.need\"",
        "up() {  # $1 = gif, $2 = its mtime",
        "  k=$(printf 'hq2%s%s' \"$1\" \"$2\" | md5sum | cut -c1-20)",
        "  o=\"$TD/$k.gif\"",
        "  if [ -s \"$o\" ]; then printf '%s\\t%s\\t%s\\n' \"$1\" \"$2\" \"$k.gif\" >> \"$GIDX\"; return 0; fi   # made by an older version: just remember it",
        "  t=\"$o.part.$$\"",
        "  if nice -n 10 timeout 120 \"$FF\" -v error -y -i \"$1\" -vf 'scale=960:540:force_original_aspect_ratio=increase:flags=lanczos,crop=960:540,unsharp=5:5:0.8:3:3:0.0,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle' -loop 0 -f gif \"$t\" 2>/dev/null && [ -s \"$t\" ]; then",
        "    mv -f \"$t\" \"$o\" && printf '%s\\t%s\\t%s\\n' \"$1\" \"$2\" \"$k.gif\" >> \"$GIDX\" && echo \"$o\"",
        "  else",
        "    rm -f \"$t\"",
        "  fi",
        "}",
        "export -f up",
        "while IFS=$'\\t' read -r p m; do printf '%s\\0%s\\0' \"$p\" \"$m\"; done < \"$T.need\" | xargs -0 -r -n2 -P 3 bash -c 'up \"$0\" \"$1\"' | wc -l"
    ].join("\n")

    // ---- Image wallpapers are drawn by awww (the renamed swww): a tiny daemon, about 2.5 MB of memory ----
    // Env: AWWW_IMG (path), AWWW_TYPE (transition type, "none" = instant), AWWW_DUR (seconds).
    // Starts awww-daemon when it is not running. Prints MISSING / FAILED so the shell can tell the user.
    readonly property string awwwScript: [
        'img="$AWWW_IMG"',
        '[ -f "$img" ] || exit 0',
        'bin=awww; command -v awww >/dev/null 2>&1 || bin=swww',
        'command -v "$bin" >/dev/null 2>&1 || { echo MISSING; exit 0; }',
        'if ! "$bin" query >/dev/null 2>&1; then',
        '  setsid -f "${bin}-daemon" >/dev/null 2>&1 </dev/null',
        '  for i in $(seq 1 40); do "$bin" query >/dev/null 2>&1 && break; sleep 0.1; done',
        'fi',
        '"$bin" img "$img" --resize crop --transition-type "${AWWW_TYPE:-grow}" --transition-duration "${AWWW_DUR:-0.9}" --transition-fps 60 --transition-bezier .22,1,.36,1 2>&1 || echo FAILED'
    ].join("\n")

    // Stops the awww daemon (an mp4 wallpaper is drawn by another program now, so awww would only waste memory)
    readonly property string awwwStopScript: "for b in awww swww; do command -v $b >/dev/null 2>&1 && $b kill >/dev/null 2>&1; pkill -x ${b}-daemon >/dev/null 2>&1; done; exit 0"

    // ---- Workshop wallpapers are drawn by the wallpaper app (main.cpp): Quickshell only sends the request ----
    // ~/.cache/qs_wallpaper_request : line 1 = workshop folder to apply (or "@clear" = Quickshell draws the wallpaper itself now)
    // The app polls this file; it is written atomically so a half written file is never read.
    readonly property string wpSendScript: [
        "req=\"$HOME/.cache/qs_wallpaper_request\"; mkdir -p \"$HOME/.cache\"",
        "tmp=\"$req.tmp.$$\"",
        "printf '%s\\n' \"$WP_TARGET\" > \"$tmp\" && mv -f \"$tmp\" \"$req\"",
        "[ \"$WP_TARGET\" = \"@clear\" ] || printf '%s\\n' \"$WP_TARGET\" > \"$HOME/.cache/qs_wallpaper_current\"",
        "if [ -p \"$HOME/.cache/wallpaper-engine-studio.ctl\" ]; then echo RUNNING; else echo OFFLINE; fi"
    ].join("\n")

    readonly property string btListScript: [
        "out=$(bluetoothctl devices Paired 2>/dev/null | grep '^Device')",
        "[ -n \"$out\" ] || out=$(bluetoothctl paired-devices 2>/dev/null | grep '^Device')",
        "printf '%s\\n' \"$out\" | while read -r _ mac name; do",
        "  [ -n \"$mac\" ] || continue",
        "  info=$(bluetoothctl info \"$mac\" 2>/dev/null)",
        "  c=$(printf '%s\\n' \"$info\" | awk '/^[[:space:]]*Connected:/{print $2; exit}')",
        "  i=$(printf '%s\\n' \"$info\" | awk -F': ' '/^[[:space:]]*Icon:/{print $2; exit}')",
        "  b=$(printf '%s\\n' \"$info\" | sed -n 's/.*Battery Percentage:.*(\\([0-9]*\\)).*/\\1/p' | head -n1)",
        "  printf '%s|%s|%s|%s|%s\\n' \"$mac\" \"$name\" \"${c:-no}\" \"$i\" \"$b\"",
        "done"
    ].join("\n")


    readonly property string recScript: [
        "mkdir -p \"$REC_DIR\" && cd \"$REC_DIR\" || exit 1",
        "f=\"clip_$(date +%F_%T).mp4\"",
        "sleep 0.8",
        "__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia gpu-screen-recorder $REC_ARGS -o \"$f\"",
        "if [ -s \"$f\" ]; then",
        "  wl-copy --type text/uri-list \"file://$PWD/$f\" && notify-send -a Recorder -i media-record \"Kayıt\" \"Panoya kopyalandı\"",
        "else",
        "  notify-send -a Recorder -u critical -i dialog-error \"Kayıt başarısız\" \"Dosya oluşturulamadı\"",
        "fi"
    ].join("\n")


    readonly property string recToggleScript: [
        "if pgrep -x gpu-screen-reco >/dev/null; then",
        "  pkill -SIGINT -x gpu-screen-reco",
        "else",
        "  setsid -f bash -c \"$REC_SCRIPT\" >/dev/null 2>&1",
        "fi"
    ].join("\n")


    // ---- CPU / RAM / temperature / frequency (control center, System tab, desktop gauges): polled every 2 s ----
    // Prints 4 lines: cpu counters, "memTotal memAvailable" (kB), temperature (C), average frequency (kHz).
    // Everything is read with bash builtins (`read`), so a tick starts ONE process instead of ~25 (cat / awk / subshells).
    readonly property string sysStatScript: [
        'read -r cpu < /proc/stat; echo "$cpu"',
        'mt=0; ma=0',
        'while read -r k v _; do',
        '  case $k in MemTotal:) mt=$v;; MemAvailable:) ma=$v; break;; esac',
        'done < /proc/meminfo',
        'echo "$mt $ma"',
        't=""',
        'for want in k10temp coretemp zenpower cpu_thermal acpitz; do',
        '  for h in /sys/class/hwmon/hwmon*; do',
        '    n=""; { read -r n < "$h/name"; } 2>/dev/null',
        '    [ "$n" = "$want" ] || continue',
        '    v=""; { read -r v < "$h/temp1_input"; } 2>/dev/null',
        '    if [ -n "$v" ]; then t=$((v / 1000)); break 2; fi',
        '  done',
        'done',
        'echo "$t"',
        's=0; c=0',
        'for f in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq; do',
        '  [ -r "$f" ] || continue',
        '  v=""; { read -r v < "$f"; } 2>/dev/null',
        '  if [ -n "$v" ]; then s=$((s + v)); c=$((c + 1)); fi',
        'done',
        'if [ "$c" -gt 0 ]; then echo $((s / c)); else echo ""; fi'
    ].join("\n")


    // ---- Wi-Fi tab (windows/controlcenter/CcWifiPage.qml): list of networks + saved profiles, and actions (nmcli) ----
    // Output: "K:<saved profile name>" lines, then "N:<in-use>:<signal>:<security>:<ssid>" lines (ssid last: it may contain colons).
    readonly property string wifiListScript: [
        "nmcli -t -f NAME,TYPE connection show 2>/dev/null | sed -n 's/:802-11-wireless$//p' | sed 's/^/K:/'",
        "nmcli -t -f IN-USE,SIGNAL,SECURITY,SSID dev wifi list --rescan no 2>/dev/null | sed 's/^/N:/'"
    ].join("\n")

    // Env: WIFI_ACT = rescan | up | open | connectpw | disconnect | forget, WIFI_SSID, WIFI_PASS (the password goes in through stdin, never on a command line)
    readonly property string wifiActScript: [
        'case "$WIFI_ACT" in',
        '  rescan) timeout 15 nmcli dev wifi rescan >/dev/null 2>&1; exit 0;;',
        '  up) timeout 35 nmcli --wait 30 connection up id "$WIFI_SSID" >/dev/null 2>&1;;',
        '  open) timeout 35 nmcli --wait 30 dev wifi connect "$WIFI_SSID" >/dev/null 2>&1;;',
        '  connectpw) printf "%s\\n" "$WIFI_PASS" | timeout 45 nmcli --ask --wait 40 dev wifi connect "$WIFI_SSID" >/dev/null 2>&1;;',
        '  disconnect) d=$(nmcli -t -f DEVICE,TYPE dev 2>/dev/null | awk -F: \'$2=="wifi"{print $1; exit}\'); [ -n "$d" ] && nmcli dev disconnect "$d" >/dev/null 2>&1;;',
        '  forget) nmcli connection delete id "$WIFI_SSID" >/dev/null 2>&1;;',
        'esac'
    ].join("\n")

    // #####################################################################
    // #  Presets
    // #####################################################################
    readonly property var kbColorModes: [ { t: "Off" }, { t: "From theme" }, { t: "From wallpaper" } ]   // aula


    // Effects whose color the firmware honours. 6 (Colourful) and 8 (Spectrum) are rainbow-only, so they are not offered.   // aula
    // >>> aula
    readonly property var kbModeList: [
        { id: 1,  name: "Static" },     { id: 2,  name: "Single On" },  { id: 3,  name: "Single Off" }, { id: 4,  name: "Glittering" },
        { id: 5,  name: "Falling" },    { id: 7,  name: "Breath" },     { id: 9,  name: "Outward" },    { id: 10, name: "Scrolling" },
        { id: 11, name: "Rolling" },    { id: 12, name: "Rotating" },   { id: 13, name: "Explode" },    { id: 14, name: "Launch" },
        { id: 15, name: "Ripples" },    { id: 16, name: "Flowing" },    { id: 17, name: "Pulsating" },  { id: 18, name: "Tilt" },
        { id: 19, name: "Shuttle" }
    ]
    // <<< aula


    // 250 ready-made colors: 25 columns x 10 rows (first column neutrals, then 24 hues; rows go light -> pastel -> muted -> dark)   // aula
    // >>> aula
    readonly property var kbPalette: {
        var out = [];
        var neutral = ["#ffffff", "#e3e3e3", "#c7c7c7", "#ababab", "#8f8f8f", "#737373", "#575757", "#3d3d3d", "#fff4e0", "#dfeaff"];
        var rows = [[1.0, 0.86], [1.0, 0.74], [1.0, 0.62], [1.0, 0.50], [1.0, 0.40], [0.9, 0.30], [0.60, 0.72], [0.50, 0.56], [0.40, 0.42], [0.75, 0.20]];
        for (var r = 0; r < rows.length; r++) {
            out.push(neutral[r]);
            for (var c = 0; c < 24; c++)
                out.push(Qt.hsla(c / 24, rows[r][0], rows[r][1], 1.0).toString());
        }
        return out;
    }
    // <<< aula


    // =====================================================================
    //  [09] COLOR PRESETS
    //       Accent and background swatches, merged palettes and the preset themes (Configuration > Colors / Themes).
    // =====================================================================
    readonly property var accentBase: [
        "#ffffff", "#ff6b6b", "#f87171", "#ff5555", "#fb4934", "#ff9e64", "#d08770", "#fab387", "#ffa94d", "#e0af68", "#fb923c", "#fe8019",
        "#f9e2af", "#ebcb8b", "#ffd43b", "#fabd2f", "#fbbf24", "#facc15", "#d79921", "#b8bb26", "#a3be8c", "#9ece6a", "#a3e635", "#8ec07c",
        "#a6e3a1", "#69db7c", "#4ade80", "#83a598", "#94e2d5", "#73daca", "#34d399", "#2dd4bf", "#8fbcbb", "#3bc9db", "#7dcfff", "#89dceb",
        "#88c0d0", "#38bdf8", "#22d3ee", "#89b4fa", "#60a5fa", "#81a1c1", "#b4befe", "#7aa2f7", "#748ffc", "#818cf8", "#bb9af7", "#a78bfa",
        "#cba6f7", "#c084fc", "#e879f9", "#da77f2", "#f5c2e7", "#b48ead", "#ff79c6", "#f472b6", "#f38ba8", "#fb7185", "#d3869b", "#bf616a"
    ]


    readonly property var themePresets: [
        { id: "mocha-mauve", name: "Mocha Mauve", bg: "#1e1e2e", accent: "#cba6f7" },
        { id: "mocha-blue", name: "Mocha Blue", bg: "#1e1e2e", accent: "#89b4fa" },
        { id: "mocha-red", name: "Mocha Red", bg: "#1e1e2e", accent: "#f38ba8" },
        { id: "mocha-green", name: "Mocha Green", bg: "#1e1e2e", accent: "#a6e3a1" },
        { id: "mocha-peach", name: "Mocha Peach", bg: "#1e1e2e", accent: "#fab387" },
        { id: "mocha-pink", name: "Mocha Pink", bg: "#1e1e2e", accent: "#f5c2e7" },
        { id: "mocha-teal", name: "Mocha Teal", bg: "#1e1e2e", accent: "#94e2d5" },
        { id: "mocha-yellow", name: "Mocha Yellow", bg: "#1e1e2e", accent: "#f9e2af" },
        { id: "mocha-lavender", name: "Mocha Lavender", bg: "#1e1e2e", accent: "#b4befe" },
        { id: "mocha-sky", name: "Mocha Sky", bg: "#1e1e2e", accent: "#89dceb" },
        { id: "macchiato-mauve", name: "Macchiato Mauve", bg: "#24273a", accent: "#c6a0f6" },
        { id: "macchiato-blue", name: "Macchiato Blue", bg: "#24273a", accent: "#8aadf4" },
        { id: "macchiato-red", name: "Macchiato Red", bg: "#24273a", accent: "#ed8796" },
        { id: "macchiato-green", name: "Macchiato Green", bg: "#24273a", accent: "#a6da95" },
        { id: "macchiato-peach", name: "Macchiato Peach", bg: "#24273a", accent: "#f5a97f" },
        { id: "macchiato-pink", name: "Macchiato Pink", bg: "#24273a", accent: "#f5bde6" },
        { id: "macchiato-teal", name: "Macchiato Teal", bg: "#24273a", accent: "#8bd5ca" },
        { id: "frappe-mauve", name: "Frappe Mauve", bg: "#303446", accent: "#ca9ee6" },
        { id: "frappe-blue", name: "Frappe Blue", bg: "#303446", accent: "#8caaee" },
        { id: "frappe-red", name: "Frappe Red", bg: "#303446", accent: "#e78284" },
        { id: "frappe-green", name: "Frappe Green", bg: "#303446", accent: "#a6d189" },
        { id: "frappe-peach", name: "Frappe Peach", bg: "#303446", accent: "#ef9f76" },
        { id: "frappe-pink", name: "Frappe Pink", bg: "#303446", accent: "#f4b8e4" },
        { id: "latte-mauve", name: "Latte Mauve", bg: "#eff1f5", accent: "#8839ef" },
        { id: "latte-blue", name: "Latte Blue", bg: "#eff1f5", accent: "#1e66f5" },
        { id: "latte-red", name: "Latte Red", bg: "#eff1f5", accent: "#d20f39" },
        { id: "latte-green", name: "Latte Green", bg: "#eff1f5", accent: "#40a02b" },
        { id: "latte-peach", name: "Latte Peach", bg: "#eff1f5", accent: "#fe640b" },
        { id: "tokyo-night-blue", name: "Tokyo Night Blue", bg: "#1a1b26", accent: "#7aa2f7" },
        { id: "tokyo-night-purple", name: "Tokyo Night Purple", bg: "#1a1b26", accent: "#bb9af7" },
        { id: "tokyo-night-cyan", name: "Tokyo Night Cyan", bg: "#1a1b26", accent: "#7dcfff" },
        { id: "tokyo-night-green", name: "Tokyo Night Green", bg: "#1a1b26", accent: "#9ece6a" },
        { id: "tokyo-night-orange", name: "Tokyo Night Orange", bg: "#1a1b26", accent: "#ff9e64" },
        { id: "tokyo-night-red", name: "Tokyo Night Red", bg: "#1a1b26", accent: "#f7768e" },
        { id: "tokyo-storm-blue", name: "Tokyo Storm Blue", bg: "#24283b", accent: "#7aa2f7" },
        { id: "tokyo-storm-purple", name: "Tokyo Storm Purple", bg: "#24283b", accent: "#bb9af7" },
        { id: "tokyo-storm-cyan", name: "Tokyo Storm Cyan", bg: "#24283b", accent: "#7dcfff" },
        { id: "tokyo-day-blue", name: "Tokyo Day Blue", bg: "#d5d6db", accent: "#34548a" },
        { id: "tokyo-day-purple", name: "Tokyo Day Purple", bg: "#d5d6db", accent: "#5a4a78" },
        { id: "dracula-pink", name: "Dracula Pink", bg: "#282a36", accent: "#ff79c6" },
        { id: "dracula-purple", name: "Dracula Purple", bg: "#282a36", accent: "#bd93f9" },
        { id: "dracula-green", name: "Dracula Green", bg: "#282a36", accent: "#50fa7b" },
        { id: "dracula-cyan", name: "Dracula Cyan", bg: "#282a36", accent: "#8be9fd" },
        { id: "dracula-orange", name: "Dracula Orange", bg: "#282a36", accent: "#ffb86c" },
        { id: "dracula-red", name: "Dracula Red", bg: "#282a36", accent: "#ff5555" },
        { id: "dracula-yellow", name: "Dracula Yellow", bg: "#282a36", accent: "#f1fa8c" },
        { id: "nord-frost", name: "Nord Frost", bg: "#2e3440", accent: "#88c0d0" },
        { id: "nord-blue", name: "Nord Blue", bg: "#2e3440", accent: "#81a1c1" },
        { id: "nord-green", name: "Nord Green", bg: "#2e3440", accent: "#a3be8c" },
        { id: "nord-yellow", name: "Nord Yellow", bg: "#2e3440", accent: "#ebcb8b" },
        { id: "nord-orange", name: "Nord Orange", bg: "#2e3440", accent: "#d08770" },
        { id: "nord-red", name: "Nord Red", bg: "#2e3440", accent: "#bf616a" },
        { id: "nord-purple", name: "Nord Purple", bg: "#2e3440", accent: "#b48ead" },
        { id: "gruvbox-yellow", name: "Gruvbox Yellow", bg: "#282828", accent: "#fabd2f" },
        { id: "gruvbox-orange", name: "Gruvbox Orange", bg: "#282828", accent: "#fe8019" },
        { id: "gruvbox-red", name: "Gruvbox Red", bg: "#282828", accent: "#fb4934" },
        { id: "gruvbox-green", name: "Gruvbox Green", bg: "#282828", accent: "#b8bb26" },
        { id: "gruvbox-aqua", name: "Gruvbox Aqua", bg: "#282828", accent: "#8ec07c" },
        { id: "gruvbox-blue", name: "Gruvbox Blue", bg: "#282828", accent: "#83a598" },
        { id: "gruvbox-purple", name: "Gruvbox Purple", bg: "#282828", accent: "#d3869b" },
        { id: "gruvbox-hard-yellow", name: "Gruvbox Hard Yellow", bg: "#1d2021", accent: "#fabd2f" },
        { id: "gruvbox-hard-orange", name: "Gruvbox Hard Orange", bg: "#1d2021", accent: "#fe8019" },
        { id: "gruvbox-hard-green", name: "Gruvbox Hard Green", bg: "#1d2021", accent: "#b8bb26" },
        { id: "gruvbox-light-orange", name: "Gruvbox Light Orange", bg: "#fbf1c7", accent: "#af3a03" },
        { id: "gruvbox-light-blue", name: "Gruvbox Light Blue", bg: "#fbf1c7", accent: "#076678" },
        { id: "gruvbox-light-green", name: "Gruvbox Light Green", bg: "#fbf1c7", accent: "#79740e" },
        { id: "rose-pine-rose", name: "Rose Pine Rose", bg: "#191724", accent: "#ebbcba" },
        { id: "rose-pine-iris", name: "Rose Pine Iris", bg: "#191724", accent: "#c4a7e7" },
        { id: "rose-pine-foam", name: "Rose Pine Foam", bg: "#191724", accent: "#9ccfd8" },
        { id: "rose-pine-gold", name: "Rose Pine Gold", bg: "#191724", accent: "#f6c177" },
        { id: "rose-pine-love", name: "Rose Pine Love", bg: "#191724", accent: "#eb6f92" },
        { id: "rose-pine-moon-rose", name: "Rose Pine Moon Rose", bg: "#232136", accent: "#ea9a97" },
        { id: "rose-pine-moon-iris", name: "Rose Pine Moon Iris", bg: "#232136", accent: "#c4a7e7" },
        { id: "rose-pine-moon-foam", name: "Rose Pine Moon Foam", bg: "#232136", accent: "#9ccfd8" },
        { id: "rose-pine-moon-gold", name: "Rose Pine Moon Gold", bg: "#232136", accent: "#f6c177" },
        { id: "rose-pine-dawn-iris", name: "Rose Pine Dawn Iris", bg: "#faf4ed", accent: "#907aa9" },
        { id: "rose-pine-dawn-rose", name: "Rose Pine Dawn Rose", bg: "#faf4ed", accent: "#d7827e" },
        { id: "rose-pine-dawn-pine", name: "Rose Pine Dawn Pine", bg: "#faf4ed", accent: "#286983" },
        { id: "kanagawa-wave", name: "Kanagawa Wave", bg: "#1f1f28", accent: "#7e9cd8" },
        { id: "kanagawa-sakura", name: "Kanagawa Sakura", bg: "#1f1f28", accent: "#d27e99" },
        { id: "kanagawa-spring", name: "Kanagawa Spring", bg: "#1f1f28", accent: "#98bb6c" },
        { id: "kanagawa-carp", name: "Kanagawa Carp", bg: "#1f1f28", accent: "#e6c384" },
        { id: "kanagawa-orange", name: "Kanagawa Orange", bg: "#1f1f28", accent: "#ffa066" },
        { id: "kanagawa-violet", name: "Kanagawa Violet", bg: "#1f1f28", accent: "#957fb8" },
        { id: "kanagawa-dragon-blue", name: "Kanagawa Dragon Blue", bg: "#181616", accent: "#8ba4b0" },
        { id: "kanagawa-dragon-orange", name: "Kanagawa Dragon Orange", bg: "#181616", accent: "#b6927b" },
        { id: "kanagawa-dragon-green", name: "Kanagawa Dragon Green", bg: "#181616", accent: "#87a987" },
        { id: "everforest-green", name: "Everforest Green", bg: "#2d353b", accent: "#a7c080" },
        { id: "everforest-aqua", name: "Everforest Aqua", bg: "#2d353b", accent: "#83c092" },
        { id: "everforest-blue", name: "Everforest Blue", bg: "#2d353b", accent: "#7fbbb3" },
        { id: "everforest-yellow", name: "Everforest Yellow", bg: "#2d353b", accent: "#dbbc7f" },
        { id: "everforest-orange", name: "Everforest Orange", bg: "#2d353b", accent: "#e69875" },
        { id: "everforest-red", name: "Everforest Red", bg: "#2d353b", accent: "#e67e80" },
        { id: "everforest-purple", name: "Everforest Purple", bg: "#2d353b", accent: "#d699b6" },
        { id: "everforest-light-green", name: "Everforest Light Green", bg: "#fdf6e3", accent: "#8da101" },
        { id: "everforest-light-blue", name: "Everforest Light Blue", bg: "#fdf6e3", accent: "#3a94c5" },
        { id: "one-dark-blue", name: "One Dark Blue", bg: "#282c34", accent: "#61afef" },
        { id: "one-dark-green", name: "One Dark Green", bg: "#282c34", accent: "#98c379" },
        { id: "one-dark-purple", name: "One Dark Purple", bg: "#282c34", accent: "#c678dd" },
        { id: "one-dark-red", name: "One Dark Red", bg: "#282c34", accent: "#e06c75" },
        { id: "one-dark-yellow", name: "One Dark Yellow", bg: "#282c34", accent: "#e5c07b" },
        { id: "one-dark-cyan", name: "One Dark Cyan", bg: "#282c34", accent: "#56b6c2" },
        { id: "one-light-blue", name: "One Light Blue", bg: "#fafafa", accent: "#4078f2" },
        { id: "one-light-purple", name: "One Light Purple", bg: "#fafafa", accent: "#a626a4" },
        { id: "solarized-dark-cyan", name: "Solarized Dark Cyan", bg: "#002b36", accent: "#2aa198" },
        { id: "solarized-dark-blue", name: "Solarized Dark Blue", bg: "#002b36", accent: "#268bd2" },
        { id: "solarized-dark-yellow", name: "Solarized Dark Yellow", bg: "#002b36", accent: "#b58900" },
        { id: "solarized-dark-orange", name: "Solarized Dark Orange", bg: "#002b36", accent: "#cb4b16" },
        { id: "solarized-dark-magenta", name: "Solarized Dark Magenta", bg: "#002b36", accent: "#d33682" },
        { id: "solarized-dark-green", name: "Solarized Dark Green", bg: "#002b36", accent: "#859900" },
        { id: "solarized-dark-violet", name: "Solarized Dark Violet", bg: "#002b36", accent: "#6c71c4" },
        { id: "solarized-light-blue", name: "Solarized Light Blue", bg: "#fdf6e3", accent: "#268bd2" },
        { id: "solarized-light-magenta", name: "Solarized Light Magenta", bg: "#fdf6e3", accent: "#d33682" },
        { id: "solarized-light-orange", name: "Solarized Light Orange", bg: "#fdf6e3", accent: "#cb4b16" },
        { id: "material-teal", name: "Material Teal", bg: "#263238", accent: "#80cbc4" },
        { id: "material-blue", name: "Material Blue", bg: "#263238", accent: "#82aaff" },
        { id: "material-purple", name: "Material Purple", bg: "#263238", accent: "#c792ea" },
        { id: "material-green", name: "Material Green", bg: "#263238", accent: "#c3e88d" },
        { id: "material-orange", name: "Material Orange", bg: "#263238", accent: "#f78c6c" },
        { id: "material-ocean-blue", name: "Material Ocean Blue", bg: "#0f111a", accent: "#82aaff" },
        { id: "material-ocean-purple", name: "Material Ocean Purple", bg: "#0f111a", accent: "#c792ea" },
        { id: "material-ocean-cyan", name: "Material Ocean Cyan", bg: "#0f111a", accent: "#89ddff" },
        { id: "palenight-purple", name: "Palenight Purple", bg: "#292d3e", accent: "#c792ea" },
        { id: "palenight-blue", name: "Palenight Blue", bg: "#292d3e", accent: "#82aaff" },
        { id: "monokai-yellow", name: "Monokai Yellow", bg: "#272822", accent: "#e6db74" },
        { id: "monokai-green", name: "Monokai Green", bg: "#272822", accent: "#a6e22e" },
        { id: "monokai-pink", name: "Monokai Pink", bg: "#272822", accent: "#f92672" },
        { id: "monokai-blue", name: "Monokai Blue", bg: "#272822", accent: "#66d9ef" },
        { id: "monokai-orange", name: "Monokai Orange", bg: "#272822", accent: "#fd971f" },
        { id: "monokai-purple", name: "Monokai Purple", bg: "#272822", accent: "#ae81ff" },
        { id: "github-dark-blue", name: "GitHub Dark Blue", bg: "#0d1117", accent: "#58a6ff" },
        { id: "github-dark-green", name: "GitHub Dark Green", bg: "#0d1117", accent: "#3fb950" },
        { id: "github-dark-purple", name: "GitHub Dark Purple", bg: "#0d1117", accent: "#bc8cff" },
        { id: "github-dark-orange", name: "GitHub Dark Orange", bg: "#0d1117", accent: "#f0883e" },
        { id: "github-dark-red", name: "GitHub Dark Red", bg: "#0d1117", accent: "#ff7b72" },
        { id: "github-dimmed-blue", name: "GitHub Dimmed Blue", bg: "#22272e", accent: "#539bf5" },
        { id: "github-dimmed-green", name: "GitHub Dimmed Green", bg: "#22272e", accent: "#57ab5a" },
        { id: "github-light-blue", name: "GitHub Light Blue", bg: "#ffffff", accent: "#0969da" },
        { id: "github-light-green", name: "GitHub Light Green", bg: "#ffffff", accent: "#1a7f37" },
        { id: "ayu-dark-orange", name: "Ayu Dark Orange", bg: "#0b0e14", accent: "#e6b450" },
        { id: "ayu-dark-blue", name: "Ayu Dark Blue", bg: "#0b0e14", accent: "#59c2ff" },
        { id: "ayu-dark-green", name: "Ayu Dark Green", bg: "#0b0e14", accent: "#aad94c" },
        { id: "ayu-dark-purple", name: "Ayu Dark Purple", bg: "#0b0e14", accent: "#d2a6ff" },
        { id: "ayu-mirage-orange", name: "Ayu Mirage Orange", bg: "#1f2430", accent: "#ffcc66" },
        { id: "ayu-mirage-blue", name: "Ayu Mirage Blue", bg: "#1f2430", accent: "#73d0ff" },
        { id: "ayu-mirage-green", name: "Ayu Mirage Green", bg: "#1f2430", accent: "#d5ff80" },
        { id: "ayu-light-orange", name: "Ayu Light Orange", bg: "#fafafa", accent: "#ff9940" },
        { id: "ayu-light-blue", name: "Ayu Light Blue", bg: "#fafafa", accent: "#399ee6" },
        { id: "oceanic-next-blue", name: "Oceanic Next Blue", bg: "#1b2b34", accent: "#6699cc" },
        { id: "oceanic-next-teal", name: "Oceanic Next Teal", bg: "#1b2b34", accent: "#5fb3b3" },
        { id: "oceanic-next-green", name: "Oceanic Next Green", bg: "#1b2b34", accent: "#99c794" },
        { id: "oceanic-next-orange", name: "Oceanic Next Orange", bg: "#1b2b34", accent: "#f99157" },
        { id: "zenburn-yellow", name: "Zenburn Yellow", bg: "#3f3f3f", accent: "#f0dfaf" },
        { id: "zenburn-cyan", name: "Zenburn Cyan", bg: "#3f3f3f", accent: "#8cd0d3" },
        { id: "zenburn-pink", name: "Zenburn Pink", bg: "#3f3f3f", accent: "#dca3a3" },
        { id: "night-owl-blue", name: "Night Owl Blue", bg: "#011627", accent: "#82aaff" },
        { id: "night-owl-mint", name: "Night Owl Mint", bg: "#011627", accent: "#7fdbca" },
        { id: "night-owl-purple", name: "Night Owl Purple", bg: "#011627", accent: "#c792ea" },
        { id: "cobalt2-yellow", name: "Cobalt2 Yellow", bg: "#193549", accent: "#ffc600" },
        { id: "cobalt2-blue", name: "Cobalt2 Blue", bg: "#193549", accent: "#0088ff" },
        { id: "synthwave-pink", name: "Synthwave Pink", bg: "#262335", accent: "#ff7edb" },
        { id: "synthwave-cyan", name: "Synthwave Cyan", bg: "#262335", accent: "#36f9f6" },
        { id: "synthwave-yellow", name: "Synthwave Yellow", bg: "#262335", accent: "#fede5d" },
        { id: "horizon-orange", name: "Horizon Orange", bg: "#1c1e26", accent: "#fab795" },
        { id: "horizon-pink", name: "Horizon Pink", bg: "#1c1e26", accent: "#e95678" },
        { id: "horizon-cyan", name: "Horizon Cyan", bg: "#1c1e26", accent: "#25b0bc" },
        { id: "poimandres-mint", name: "Poimandres Mint", bg: "#1b1e28", accent: "#5de4c7" },
        { id: "poimandres-blue", name: "Poimandres Blue", bg: "#1b1e28", accent: "#add7ff" },
        { id: "poimandres-pink", name: "Poimandres Pink", bg: "#1b1e28", accent: "#d0679d" },
        { id: "moonlight-blue", name: "Moonlight Blue", bg: "#222436", accent: "#82aaff" },
        { id: "moonlight-purple", name: "Moonlight Purple", bg: "#222436", accent: "#c099ff" },
        { id: "moonlight-cyan", name: "Moonlight Cyan", bg: "#222436", accent: "#86e1fc" },
        { id: "carbonfox-blue", name: "Carbonfox Blue", bg: "#161616", accent: "#78a9ff" },
        { id: "carbonfox-pink", name: "Carbonfox Pink", bg: "#161616", accent: "#ee5396" },
        { id: "carbonfox-cyan", name: "Carbonfox Cyan", bg: "#161616", accent: "#33b1ff" },
        { id: "carbonfox-green", name: "Carbonfox Green", bg: "#161616", accent: "#42be65" },
        { id: "nightfox-blue", name: "Nightfox Blue", bg: "#192330", accent: "#719cd6" },
        { id: "nightfox-cyan", name: "Nightfox Cyan", bg: "#192330", accent: "#63cdcf" },
        { id: "nightfox-orange", name: "Nightfox Orange", bg: "#192330", accent: "#f4a261" },
        { id: "dawnfox-pink", name: "Dawnfox Pink", bg: "#faf4ed", accent: "#b4637a" },
        { id: "dawnfox-teal", name: "Dawnfox Teal", bg: "#faf4ed", accent: "#56949f" },
        { id: "iceberg-blue", name: "Iceberg Blue", bg: "#161821", accent: "#84a0c6" },
        { id: "iceberg-cyan", name: "Iceberg Cyan", bg: "#161821", accent: "#89b8c2" },
        { id: "iceberg-purple", name: "Iceberg Purple", bg: "#161821", accent: "#a093c7" },
        { id: "sonokai-yellow", name: "Sonokai Yellow", bg: "#2c2e34", accent: "#e7c664" },
        { id: "sonokai-green", name: "Sonokai Green", bg: "#2c2e34", accent: "#9ed072" },
        { id: "sonokai-blue", name: "Sonokai Blue", bg: "#2c2e34", accent: "#76cce0" },
        { id: "sonokai-red", name: "Sonokai Red", bg: "#2c2e34", accent: "#fc5d7c" },
        { id: "amoled-white", name: "AMOLED White", bg: "#000000", accent: "#ffffff" },
        { id: "amoled-red", name: "AMOLED Red", bg: "#000000", accent: "#ff5252" },
        { id: "amoled-green", name: "AMOLED Green", bg: "#000000", accent: "#69f0ae" },
        { id: "amoled-blue", name: "AMOLED Blue", bg: "#000000", accent: "#448aff" },
        { id: "amoled-purple", name: "AMOLED Purple", bg: "#000000", accent: "#b388ff" },
        { id: "amoled-orange", name: "AMOLED Orange", bg: "#000000", accent: "#ffab40" },
        { id: "amoled-cyan", name: "AMOLED Cyan", bg: "#000000", accent: "#18ffff" },
        { id: "amoled-pink", name: "AMOLED Pink", bg: "#000000", accent: "#ff80ab" },
        { id: "amoled-yellow", name: "AMOLED Yellow", bg: "#000000", accent: "#ffff8d" },
        { id: "charcoal-teal", name: "Charcoal Teal", bg: "#121212", accent: "#03dac6" },
        { id: "charcoal-purple", name: "Charcoal Purple", bg: "#121212", accent: "#bb86fc" },
        { id: "deep-ocean-aqua", name: "Deep Ocean", bg: "#0b1d3a", accent: "#4fd1c5" },
        { id: "deep-forest-mint", name: "Deep Forest", bg: "#1b2a1f", accent: "#86efac" },
        { id: "deep-plum-lilac", name: "Deep Plum", bg: "#2b1b3d", accent: "#d8b4fe" },
        { id: "deep-wine-rose", name: "Deep Wine", bg: "#3d1b1b", accent: "#fda4af" },
        { id: "deep-amber-amber", name: "Deep Amber", bg: "#3b2a14", accent: "#fcd34d" },
        { id: "deep-midnight-sky", name: "Deep Midnight", bg: "#0a2540", accent: "#7dd3fc" },
        { id: "deep-teal-aqua", name: "Deep Teal", bg: "#0d3b3b", accent: "#5eead4" },
        { id: "deep-moss-lime", name: "Deep Moss", bg: "#1f3d1f", accent: "#bef264" },
        { id: "deep-berry-pink", name: "Deep Berry", bg: "#3a1230", accent: "#f9a8d4" }
    ]


    readonly property var colorModes: [
        { t: "Off",        s: "Manual colors" },
        { t: "Accent",     s: "Only the accent" },
        { t: "Background", s: "Only the background" },
        { t: "Both",       s: "Accent + background" }
    ]


    readonly property var bgBase: [
        "#000000", "#0a0a0a", "#0d0d0d", "#121212", "#181818", "#1c1c1c", "#212121", "#262626", "#2b2b2b", "#3a3a3a", "#525252", "#4c566a",
        "#11111b", "#1e1e2e", "#313244", "#1a1b26", "#24283b", "#282a36", "#2e3440", "#191724", "#1f1f28", "#282c34", "#2d353b", "#282828",
        "#1d2021", "#002b36", "#0f172a", "#1e293b", "#18181b", "#1c1917", "#0b1d3a", "#0a2540", "#172554", "#1e1b4b", "#1d3f8f", "#4338ca",
        "#0f2a2a", "#0d3b3b", "#134e4a", "#0f766e", "#0e7490", "#1b2a1f", "#1f3d1f", "#14532d", "#15803d", "#2b1b3d", "#3b0764", "#7e22ce",
        "#3d1b1b", "#3a1230", "#4a044e", "#500724", "#431407", "#422006", "#3b2a14", "#2d1b2e", "#a16207", "#c2410c", "#b91c1c", "#be185d"
    ]


    readonly property var animSliderModel: [
        { key: "morph", label: "Open / close duration", min: 0,  max: 800,  step: 10 },
        { key: "over",  label: "Overshoot (OutBack easing, 0 = no bounce)", min: 0, max: 25, step: 1 },
        { key: "slide", label: "Slide-in duration",     min: 0,  max: 800,  step: 10 },
        { key: "content", label: "Content slide-in speed (menus, buttons)", min: 0, max: 800, step: 10 },
        { key: "dot",   label: "Desktop dot duration", min: 0,  max: 1200, step: 10 },
        { key: "ui",    label: "Small effects speed",   min: 25, max: 300,  step: 5 }
    ]


    readonly property var fontModel: [
        { key: "fsize",  label: "Font size",      min: 70, max: 150, step: 5 },
        { key: "fspace", label: "Letter spacing", min: -10, max: 30, step: 1 }
    ]


    // ---- Island (Config > Island) ----
    readonly property var islandPillModel: [
        { key: "pillw", label: "Pill width", min: 60, max: 260, step: 2 },
        { key: "pillh", label: "Pill height", min: 26, max: 64, step: 1 }
    ]

    readonly property var trackAnimModel: [
        { key: "trackms", label: "Animation duration (lower = faster)", min: 150, max: 1200, step: 10 }
    ]

    // ---- Config > Animations: lock screen speed ----
    readonly property var lockAnimModel: [
        { key: "lockspeed", label: "Screensaver animation speed (higher = faster)", min: 40, max: 300, step: 10 }
    ]

    // ---- Config > Wallpaper: awww transition speed (used when it does not follow the shell's animation speed) ----
    readonly property var wpAnimModel: [
        { key: "wpspeed", label: "Wallpaper transition speed (higher = faster)", min: 25, max: 400, step: 5 }
    ]

    // ---- Config > Extras ----
    readonly property var lockMinModel: [
        { key: "lockmin", label: "Start the screensaver after this many minutes without input", min: 1, max: 60, step: 1 }
    ]

    readonly property var lockLookModel: [
        { key: "lockblur", label: "Screensaver wallpaper blur (0 = sharp)", min: 0, max: 100, step: 5 },
        { key: "lockglow", label: "Screensaver clock glow (0 = off)", min: 0, max: 100, step: 5 }
    ]

    // fetch logo sizes (100 % = automatic size). The lock screen's one is only used when the logo is switched on.
    readonly property var fetchSizeModel: [
        { key: "fetchsize", label: "fetch tab logo size (control center)", min: 40, max: 250, step: 5 }
    ]
    readonly property var fetchWidgetSizeModel: [
        { key: "fetchwsize", label: "fetch desktop widget logo size", min: 40, max: 250, step: 5 }
    ]
    readonly property var lockFetchSizeModel: [
        { key: "lockfetchsize", label: "fetch logo size under the screensaver clock", min: 40, max: 250, step: 5 }
    ]

    readonly property var clipCountModel: [
        { key: "clipcount", label: "Entries listed when you type \"clipboard\"", min: 1, max: 30, step: 1 }
    ]

    // matugen scheme types (matugen image --type)
    readonly property var matugenSchemes: [
        { id: "scheme-tonal-spot", label: "Tonal Spot" },
        { id: "scheme-vibrant", label: "Vibrant" },
        { id: "scheme-expressive", label: "Expressive" },
        { id: "scheme-content", label: "Content" },
        { id: "scheme-fidelity", label: "Fidelity" },
        { id: "scheme-fruit-salad", label: "Fruit Salad" },
        { id: "scheme-rainbow", label: "Rainbow" },
        { id: "scheme-neutral", label: "Neutral" },
        { id: "scheme-monochrome", label: "Monochrome" },
        { id: "scheme-smart", label: "Smart" }
    ]

    // ---- Effects (blur / shadow) ----
    readonly property var fxBlurModel: [
        { key: "glass", label: "Glass opacity (lower = more see-through)", min: 30, max: 95, step: 1 }
    ]

    readonly property var fxBgModel: [
        { key: "bglight", label: "Background lightness", min: 4, max: 40, step: 1 },
        { key: "bgtint",  label: "Color tint strength",   min: 0, max: 100, step: 5 }
    ]

    readonly property var fxShadowModel: [
        { key: "shlevel", label: "Shadow intensity", min: 0, max: 100, step: 5 },
        { key: "shsize",  label: "Shadow size",      min: 8, max: 40,  step: 2 }
    ]

    readonly property var widgetDefaults: ({ day: { dx: 0, dy: -188 }, clock: { dx: 0, dy: 0 }, cava: { dx: 0, dy: 250 }, music: { dx: 0, dy: 112 },
                                            cpu: { dx: -700, dy: -270 }, ram: { dx: -700, dy: 0 }, gpu: { dx: -700, dy: 270 },
                                            fetch: { dx: 700, dy: 0 } })

    // #####################################################################
    // #  Strings
    // #####################################################################
    readonly property var _dayNames: I18n.lang === "tr" ? ["PAZAR","PAZARTESİ","SALI","ÇARŞAMBA","PERŞEMBE","CUMA","CUMARTESİ"] : ["SUNDAY","MONDAY","TUESDAY","WEDNESDAY","THURSDAY","FRIDAY","SATURDAY"]


    readonly property var _dayNamesEn: I18n.lang === "tr" ? ["Pazar", "Pazartesi", "Salı", "Çarşamba", "Perşembe", "Cuma", "Cumartesi"] : ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    readonly property var _monthNamesEn: I18n.lang === "tr" ? ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"] : ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

    readonly property var _monthNamesUp: I18n.lang === "tr" ? ["OCAK", "ŞUBAT", "MART", "NİSAN", "MAYIS", "HAZİRAN", "TEMMUZ", "AĞUSTOS", "EYLÜL", "EKİM", "KASIM", "ARALIK"] : ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER", "OCTOBER", "NOVEMBER", "DECEMBER"]


    readonly property var ccTileModel: [
        { id: "bt",        label: I18n.tr("Bluetooth") },
        { id: "dnd",       label: I18n.tr("Do Not Disturb") },
        { id: "night",     label: I18n.tr("Night Light") },
        { id: "ada",       label: I18n.tr("Island Mode") },
        { id: "wpaccent",  label: I18n.tr("Accent Color") }
    ]


    readonly property var powerModel: [
        { icon: "󰐥",   label: I18n.tr("Shut Down") },
        { icon: "󰜉", label: I18n.tr("Restart") },
        { icon: "󰗽",  label: I18n.tr("Log Out") },
        { icon: "󰌾",    label: I18n.tr("Screensaver") }
    ]


    readonly property var ccTopTabs: [
        { id: "main", label: I18n.tr("General"), aliases: "home overview" },
        { id: "sys", label: "fetch", aliases: "system cpu ram gpu fetch neofetch fastfetch logo" },
        { id: "wifi", label: "Wi-Fi", aliases: "wifi wi-fi wlan network internet ag baglanti kablosuz" },
        { id: "bt", label: I18n.tr("Bluetooth"), aliases: "bluetooth" },
        { id: "nd", label: I18n.tr("Navidrome"), aliases: "music muzik song sarki player subsonic" },
        { id: "sw", label: I18n.tr("Timer"), aliases: "timer clock stopwatch kronometre" },
        { id: "server", label: I18n.tr("Server"), aliases: "podman containers ssh" },
        { id: "phr", label: I18n.tr("Phrases"), aliases: "quote quotes sentence word text cumle kelime soz motivation" }
    ]

    readonly property var cfgSubTabs: [
        // group = the heading in the Config sidebar (the order here is the order there)
        { id: "themes", group: "APPEARANCE", label: I18n.tr("Themes"), aliases: "theme preset" },
        { id: "colors", group: "APPEARANCE", label: I18n.tr("Colors"), aliases: "color background accent" },
        { id: "fx", group: "APPEARANCE", label: I18n.tr("Effects"), aliases: "blur shadow glass" },
        { id: "font", group: "APPEARANCE", label: I18n.tr("Font"), aliases: "fonts typography" },
        { id: "anim", group: "APPEARANCE", label: I18n.tr("Animation"), aliases: "animations motion custom hyprland workspace" },
        { id: "island", group: "SHELL", label: I18n.tr("Island"), aliases: "pill width height size boyut genislik uzunluk song change animation speed fade sarki gecis animasyon hiz" },
        { id: "widgets", group: "SHELL", label: I18n.tr("Widgets"), aliases: "widget hide show desktop clock cava music cpu ram gpu system" },
        { id: "wp", group: "SHELL", label: I18n.tr("Picker"), aliases: "wallpaper picker" },
        { id: "auto", group: "SHELL", label: I18n.tr("Auto"), aliases: "wallpaper colors automatic keyboard rgb aula border window" },   // aula-or: { id: "auto", group: "SHELL", label: I18n.tr("Auto"), aliases: "wallpaper colors automatic border window" },
        { id: "general", group: "SYSTEM", label: I18n.tr("General"), aliases: "language dil turkce turkish english tr en wifi bluetooth tabs sekme config file ayar dosyasi" },
        { id: "conn", group: "SYSTEM", label: I18n.tr("Connections"), aliases: "ip address server ssh navidrome search adres sunucu baglanti" },
        { id: "extras", group: "SYSTEM", label: I18n.tr("Extras"), aliases: "matugen material you scheme lock screen screensaver kilit ekrani ekran koruyucu idle timeout bosta clipboard pano history gecmis cliphist" },
        { id: "kbmodes", group: "HARDWARE", label: I18n.tr("Keyboard Modes"), aliases: "keyboard klavye rgb aula led lighting mode effect efekt battery sarj pil" },   // aula
        { id: "kbcolors", group: "HARDWARE", label: I18n.tr("Keyboard Colors"), aliases: "keyboard klavye rgb aula led color palette renk" }   // aula
    ]

    readonly property var ndSubTabs: [
        { id: "player", label: I18n.tr("Player"), aliases: "music muzik player subsonic" },
        { id: "dl", label: I18n.tr("Song Download"), aliases: "download indir indirme sarki muzik youtube yt-dlp cover kapak" }
    ]


    readonly property var moodFaces: ["^_^", "._.", "T_T"]

    readonly property var moodLabels: [I18n.tr("Chilling"), I18n.tr("Working..."), I18n.tr("Struggling")]

    readonly property var moodColors: ["#A6E3A1", "#F9E2AF", "#F38BA8"]



    // ---- notifications sent by the shell itself ----
    readonly property string fontChangedTitle: "Font changed"
    function fontChangedBody(family) { return "The UI font is now " + family; }
}
