#!/usr/bin/env bash
# qs-shader.sh - helper of the shell for GLSL shader wallpapers drawn by neowall (github.com/1ay1/neowall).
#
#   qs-shader.sh probe                 neowall installed + knows `render`?   prints MISSING | NORENDER | OK
#   qs-shader.sh previews <dir>        one preview jpg per shader of <dir> that has none yet (picker cards).  prints how many were made
#   qs-shader.sh apply <shader>        colour source for a shader that was just applied.                   prints FRAME <jpg> | DARK | NORENDER | NOFRAME | NOFILE
#   qs-shader.sh accent <image>        no matugen? ImageMagick picks an accent colour.                      prints #rrggbb
#
# How a frame is made: `neowall render <shader>` draws ONE frame offscreen into a PNG (the wallpaper daemon is not touched). ImageMagick shrinks
# it to a 960x540 jpg: that jpg is the card in the wallpaper picker AND the picture the colours are taken from (matugen, or `accent` below).
# Only flags that this neowall build lists in `neowall render --help` are used, and every attempt falls back to the plain form, so a
# different neowall version still works. Thumbnails go to ~/.cache/qs-wp-thumbs and are remembered in the same index the picker uses
# (index.tsv: path <TAB> mtime <TAB> file), so a shader is rendered once, and again only when its file changes.
set -u

TD="${QS_THUMB_DIR:-$HOME/.cache/qs-wp-thumbs}"
IDX="$TD/index.tsv"
FAIL="$TD/shaderfail.txt"
RENDER_SECONDS="${QS_SHADER_TIME:-4}"          # moment of the animation that is shown (only when neowall has a time flag)
RENDER_TIMEOUT="${QS_SHADER_TIMEOUT:-40}"

have() { command -v "$1" >/dev/null 2>&1; }
IM=$(command -v magick || command -v convert || true)
FF=$(command -v ffmpeg || true)

# neowall is installed and has the `render` command (older builds only have the daemon)
render_supported() {
    have neowall || return 1
    timeout 6 neowall --help 2>&1 </dev/null | grep -qiw render
}

# render_frame <shader> <out.png>: 0 when out.png exists afterwards
render_frame() {
    local s="$1" o="$2" help tf="" f tmpd base
    rm -f "$o"
    help=$(timeout 6 neowall render --help 2>&1 </dev/null || true)
    for f in --time --at --seconds; do
        case "$help" in *"$f"*) tf="$f"; break ;; esac
    done
    base=$(basename "$s"); base="${base%.*}"
    # 1) path + time flag + -o   2) path + -o   (a build whose help does not list a flag never sees it)
    if [ -n "$tf" ]; then
        timeout "$RENDER_TIMEOUT" neowall render "$s" "$tf" "$RENDER_SECONDS" -o "$o" </dev/null >/dev/null 2>&1
        [ -s "$o" ] && return 0
        rm -f "$o"
    fi
    timeout "$RENDER_TIMEOUT" neowall render "$s" -o "$o" </dev/null >/dev/null 2>&1
    [ -s "$o" ] && return 0
    rm -f "$o"
    # 3) no -o: neowall writes <name>.png into the current folder (try the path, then the bare shader name)
    tmpd=$(mktemp -d) || return 1
    local arg
    for arg in "$s" "$base"; do
        ( cd "$tmpd" && timeout "$RENDER_TIMEOUT" neowall render "$arg" </dev/null >/dev/null 2>&1 )
        local p; p=$(find "$tmpd" -maxdepth 1 -type f -iname '*.png' | head -n1)
        if [ -n "$p" ] && [ -s "$p" ]; then mv -f "$p" "$o"; rm -rf "$tmpd"; return 0; fi
    done
    rm -rf "$tmpd"
    return 1
}

# make_thumb <png> <out.jpg>: 960x540 card picture (ImageMagick; ffmpeg or a plain copy when it is missing)
make_thumb() {
    local in="$1" out="$2"
    if [ -n "$IM" ]; then
        "$IM" "${in}[0]" -auto-orient -thumbnail 960x540^ -gravity center -extent 960x540 -quality 85 "$out" 2>/dev/null
    elif [ -n "$FF" ]; then
        "$FF" -v error -y -i "$in" -vf 'scale=960:540:force_original_aspect_ratio=increase,crop=960:540' "$out" 2>/dev/null
    else
        cp -f "$in" "$out"
    fi
    [ -s "$out" ]
}

# the key the picker uses for a file: md5(path + find's %T@ mtime), so the thumbnail name matches what Scripts.wpScanScript looks up
file_mtime() { find "$1" -maxdepth 0 -printf '%T@' 2>/dev/null; }
thumb_key() { printf '%s%s' "$1" "$2" | md5sum | cut -c1-20; }

remember() {   # remember <path> <mtime> <jpg name>
    touch "$IDX"
    printf '%s\t%s\t%s\n' "$1" "$2" "$3" >> "$IDX"
}

# mean brightness 0..1 of an image (empty when ImageMagick is missing)
brightness() {
    [ -n "$IM" ] || return 0
    "$IM" "${1}[0]" -colorspace Gray -format '%[fx:mean]' info: 2>/dev/null
}

# ---- accent colour without matugen: the most colourful of 8 dominant colours, lifted to a readable brightness ----
accent() {
    [ -n "$IM" ] || return 1
    "$IM" "${1}[0]" -resize 96x96! -colors 8 -depth 8 -format %c histogram:info:- 2>/dev/null | awk '
        function hx(s,   i, v) { v = 0; s = tolower(s); for (i = 1; i <= length(s); i++) v = v * 16 + index("0123456789abcdef", substr(s, i, 1)) - 1; return v }
        {
            if (!match($0, /#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]/)) next
            h = substr($0, RSTART + 1, 6); n = $1 + 0
            r = hx(substr(h, 1, 2)); g = hx(substr(h, 3, 2)); b = hx(substr(h, 5, 2))
            mx = r; if (g > mx) mx = g; if (b > mx) mx = b
            mn = r; if (g < mn) mn = g; if (b < mn) mn = b
            v = mx / 255; s = (mx > 0) ? (mx - mn) / mx : 0
            sc = (v >= 0.2) ? (s + 0.05) * sqrt(n) : 0           # dark colours never win, grey ones only when nothing else is there
            if (sc > best) { best = sc; R = r; G = g; B = b }
        }
        END {
            if (best <= 0) { R = 137; G = 180; B = 250 }          # an all-black picture: a neutral blue
            mx = R; if (G > mx) mx = G; if (B > mx) mx = B
            if (mx > 0 && mx < 153) { k = 153 / mx; R = int(R * k); G = int(G * k); B = int(B * k) }
            if (R > 255) R = 255; if (G > 255) G = 255; if (B > 255) B = 255
            printf "#%02x%02x%02x\n", R, G, B
        }'
}

case "${1:-}" in
probe)
    have neowall || { echo MISSING; exit 0; }
    render_supported && echo OK || echo NORENDER
    ;;

previews)
    dir="${2:-}"
    [ -d "$dir" ] || { echo 0; exit 0; }
    have neowall || { echo 0; exit 0; }
    render_supported || { echo NORENDER; exit 0; }
    mkdir -p "$TD"; touch "$IDX" "$FAIL"
    renice -n 10 $$ >/dev/null 2>&1 || true      # a background job: the desktop comes first
    work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
    made=0
    while IFS=$'\t' read -r m p; do
        [ -n "$p" ] || continue
        k=$(thumb_key "$p" "$m")
        if [ -s "$TD/$k.jpg" ]; then
            awk -F'\t' -v p="$p" -v m="$m" '$1 == p && $2 == m { f = 1 } END { exit !f }' "$IDX" || remember "$p" "$m" "$k.jpg"
            continue
        fi
        grep -qxF "$k" "$FAIL" 2>/dev/null && continue            # tried before and it did not render: not again until the file changes
        if render_frame "$p" "$work/f.png" 2>/dev/null && make_thumb "$work/f.png" "$TD/$k.jpg"; then
            remember "$p" "$m" "$k.jpg"; made=$((made + 1))
        else
            printf '%s\n' "$k" >> "$FAIL"
        fi
        rm -f "$work/f.png"
    done < <(find "$dir" -maxdepth 1 -type f \( -iname '*.glsl' -o -iname '*.frag' \) -printf '%T@\t%p\n' 2>/dev/null)
    echo "$made"
    ;;

apply)
    s="${2:-}"
    [ -f "$s" ] || { echo NOFILE; exit 0; }
    have neowall || { echo NORENDER; exit 0; }
    mkdir -p "$TD"; touch "$IDX"
    m=$(file_mtime "$s"); k=$(thumb_key "$s" "$m"); jpg="$TD/$k.jpg"
    if [ ! -s "$jpg" ]; then
        render_supported || { echo NORENDER; exit 0; }
        work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
        if render_frame "$s" "$work/f.png" && make_thumb "$work/f.png" "$jpg"; then
            remember "$s" "$m" "$k.jpg"
        else
            echo NOFRAME; exit 0
        fi
    fi
    # an (almost) black frame has no colours worth taking: the palette of the last wallpaper stays
    b=$(brightness "$jpg")
    if [ -n "$b" ] && awk -v b="$b" 'BEGIN { exit !(b < 0.015) }'; then echo DARK; exit 0; fi
    echo "FRAME $jpg"
    ;;

accent)
    accent "${2:-}"
    ;;

*)
    echo "usage: qs-shader.sh probe | previews <dir> | apply <shader> | accent <image>" >&2
    exit 2
    ;;
esac
