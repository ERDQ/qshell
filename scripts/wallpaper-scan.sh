#!/usr/bin/env bash
# wallpaper-scan.sh
# Wallpaper scan: ONLY the chosen folder (images, mp4; chosen with w/ in the launcher) + Steam workshop (431960, sub folders only).
# Output: 4 lines per item -> target / preview / title / source
TD="$HOME/.cache/qs-wp-thumbs"; mkdir -p "$TD"
IM=$(command -v magick || command -v convert)
FF=$(command -v ffmpeg)
WS="$HOME/.local/share/Steam/steamapps/workshop/content/431960"
LIST=$(mktemp) || exit 1
trap 'rm -f "$LIST" "$LIST".*' EXIT

scan_dir() {  # $1 = dir, $2 = source label  (gif is NOT applied as a wallpaper, so it is not listed here)
  [ -d "$1" ] || return 0
  find "$1" -maxdepth 1 -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.bmp' -o -iname '*.mp4' \) -printf '%T@\t%p\n' 2>/dev/null |
  while IFS=$'\t' read -r m f; do
    b=${f##*/}
    printf '%s\t%s\t%s\t%s\t%s\n' "$m" "$f" "$f" "${b%.*}" "$2"
  done >> "$LIST"
}

scan_dir "$WP_DIR" "Folder"

# Steam workshop: one item per sub folder. The item itself is applied by the wallpaper app (only the folder path is sent),
# the preview (gif / jpg / png) is only used for the picker card.
if [ -d "$WS" ]; then
  for d in "$WS"/*/; do
    [ -d "$d" ] || continue
    d=${d%/}
    [ -f "$d/project.json" ] || continue
    grep -qi '"type"[[:space:]]*:[[:space:]]*"application"' "$d/project.json" 2>/dev/null && continue
    m=$(stat -c %Y "$d" 2>/dev/null)
    pv=""
    for n in preview.gif preview.jpg preview.jpeg preview.png preview.webp; do
      [ -f "$d/$n" ] && { pv="$d/$n"; break; }
    done
    [ -z "$pv" ] && pv=$(find "$d" -maxdepth 1 -type f \( -iname '*.gif' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) | head -n1)
    title=$(grep -m1 -o '"title"[[:space:]]*:[[:space:]]*"[^"]*"' "$d/project.json" 2>/dev/null | sed 's/^"title"[[:space:]]*:[[:space:]]*"//; s/"$//')
    [ -z "$title" ] && title=${d##*/}
    printf '%s\t%s\t%s\t%s\t%s\n' "$m" "$d" "${pv:--}" "$title" "Workshop" >> "$LIST"
  done
fi

# newest first, drop duplicate targets
sort -t$'\t' -k1,1 -rn "$LIST" | awk -F'\t' '!seen[$2]++' > "$LIST.sorted"

# list of gif previews for the background enhancer (written atomically)
cut -f3 "$LIST.sorted" | grep -i '\.gif$' | sort -u > "$HOME/.cache/qs-wp-gifs.tmp" 2>/dev/null
mv -f "$HOME/.cache/qs-wp-gifs.tmp" "$HOME/.cache/qs-wp-gifs.txt"

# ---- preview thumbnails: ONE index file (~/.cache/qs-wp-thumbs/index.tsv: path <TAB> mtime <TAB> thumb) remembers what was already made.
# A scan only looks the items up in it (no per-file processes) and makes thumbnails ONLY for items that are not in it yet (new files).
IDX="$TD/index.tsv"; GIDX="$TD/gifindex.tsv"; touch "$IDX" "$GIDX"
# forget index entries whose thumbnail file was deleted
ls -1 "$TD" > "$LIST.ls"
for X in "$IDX" "$GIDX"; do
  awk -F'\t' 'FILENAME==ARGV[1]{ex[$0]=1;next} ($3 in ex)' "$LIST.ls" "$X" > "$X.new" && mv -f "$X.new" "$X"
done

gen() {  # $1 = out, $2 = in, $3 = mtime, $4 = thumb name
  case "${2,,}" in
    *.mp4) [ -n "$FF" ] && { "$FF" -v error -y -ss 1 -i "$2" -frames:v 1 -vf 'scale=960:540:force_original_aspect_ratio=increase,crop=960:540' "$1" 2>/dev/null \
             || "$FF" -v error -y -i "$2" -frames:v 1 -vf 'scale=960:540:force_original_aspect_ratio=increase,crop=960:540' "$1" 2>/dev/null; } ;;
    *) [ -n "$IM" ] && "$IM" "${2}[0]" -auto-orient -thumbnail 960x540^ -gravity center -extent 960x540 -quality 85 "$1" 2>/dev/null ;;
  esac
  [ -s "$1" ] && printf '%s\t%s\t%s\n' "$2" "$3" "$4" >> "$IDX"
}
export -f gen; export IM FF IDX

# items (not gif) that are not in the index yet
awk -F'\t' 'FILENAME==ARGV[1]{have[$1"\t"$2]=1;next} { p=$3; lp=tolower(p); if (p=="-" || lp ~ /\.(gif)$/) next; if (!((p "\t" $1) in have)) print p "\t" $1 }' "$IDX" "$LIST.sorted" > "$LIST.need"
while IFS=$'\t' read -r p m; do
  k=$(printf '%s%s' "$p" "$m" | md5sum | cut -c1-20)
  if [ -s "$TD/$k.jpg" ]; then printf '%s\t%s\t%s\n' "$p" "$m" "$k.jpg" >> "$IDX"; continue; fi   # made by an older version: just remember it
  printf '%s\0%s\0%s\0%s\0' "$TD/$k.jpg" "$p" "$m" "$k.jpg"
done < "$LIST.need" | xargs -0 -r -n4 -P 6 bash -c 'gen "$0" "$1" "$2" "$3"'

# mtimes of the gif previews (one stat call), then print 4 lines per item: target / preview / title / source
cut -f3 "$LIST.sorted" | grep -i '\.gif$' | sort -u | xargs -d '\n' -r stat -c $'%n\t%Y' 2>/dev/null > "$LIST.gifm"
awk -F'\t' -v td="$TD" '
  FILENAME==ARGV[1] { th[$1 "\t" $2]=$3; next }
  FILENAME==ARGV[2] { gth[$1 "\t" $2]=$3; next }
  FILENAME==ARGV[3] { gm[$1]=$2; next }
  { m=$1; f=$2; p=$3; t=$4; s=$5; lp=tolower(p)
    if (p == "-") pv = ""
    else if (lp ~ /\.gif$/) { g=gth[p "\t" gm[p]]; pv = (g != "") ? td "/" g : p }   # the ffmpeg-enhanced copy when it already exists
    else { g=th[p "\t" m]; if (g != "") pv = td "/" g; else pv = (lp ~ /\.(mp4)$/) ? "" : p }
    print f; print pv; print t; print s }' "$IDX" "$GIDX" "$LIST.gifm" "$LIST.sorted"
