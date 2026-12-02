#!/usr/bin/env bash
# wallpaper-previews.sh
# Small gif previews look blurry on the big picker cards: ffmpeg upscales + sharpens them once in the
# background (cached) and the list is refreshed when new copies are ready.
# Makes small gif previews sharper: upscales them to the card size (lanczos) and sharpens a little,
# once per gif. What was already done is remembered in ~/.cache/qs-wp-thumbs/gifindex.tsv (path <TAB> mtime <TAB> file), so a run
# only touches NEW gifs. Prints how many new files were produced.
TD="$HOME/.cache/qs-wp-thumbs"; mkdir -p "$TD"
FF=$(command -v ffmpeg); [ -n "$FF" ] || { echo 0; exit 0; }
L="$HOME/.cache/qs-wp-gifs.txt"; [ -s "$L" ] || { echo 0; exit 0; }
GIDX="$TD/gifindex.tsv"; touch "$GIDX"
T=$(mktemp) || exit 1; trap 'rm -f "$T" "$T".*' EXIT
export TD FF GIDX
grep -v '^$' "$L" | xargs -d '\n' -r stat -c $'%n\t%Y' 2>/dev/null > "$T.gm"
awk -F'\t' 'FILENAME==ARGV[1]{have[$1 "\t" $2]=1;next} !(($1 "\t" $2) in have)' "$GIDX" "$T.gm" > "$T.need"
up() {  # $1 = gif, $2 = its mtime
  k=$(printf 'hq2%s%s' "$1" "$2" | md5sum | cut -c1-20)
  o="$TD/$k.gif"
  if [ -s "$o" ]; then printf '%s\t%s\t%s\n' "$1" "$2" "$k.gif" >> "$GIDX"; return 0; fi   # made by an older version: just remember it
  t="$o.part.$$"
  if nice -n 10 timeout 120 "$FF" -v error -y -i "$1" -vf 'scale=960:540:force_original_aspect_ratio=increase:flags=lanczos,crop=960:540,unsharp=5:5:0.8:3:3:0.0,split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle' -loop 0 -f gif "$t" 2>/dev/null && [ -s "$t" ]; then
    mv -f "$t" "$o" && printf '%s\t%s\t%s\n' "$1" "$2" "$k.gif" >> "$GIDX" && echo "$o"
  else
    rm -f "$t"
  fi
}
export -f up
while IFS=$'\t' read -r p m; do printf '%s\0%s\0' "$p" "$m"; done < "$T.need" | xargs -0 -r -n2 -P 3 bash -c 'up "$0" "$1"' | wc -l
