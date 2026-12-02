#!/usr/bin/env bash
# run-command.sh
w=$(printf '%s' "$QS_CMD" | awk '{print $1}')
gui=0
case "$w" in *[!A-Za-z0-9_.+-]*|"") ;; *)
  if grep -lEs "^Exec=([^ ]*/)?$w( |$)" "$HOME"/.local/share/applications/*.desktop /usr/share/applications/*.desktop /var/lib/flatpak/exports/share/applications/*.desktop 2>/dev/null | xargs -r grep -LiE '^Terminal=true' 2>/dev/null | grep -q .; then gui=1; fi ;;
esac
if [ $gui -eq 0 ]; then
  setsid kitty -e zsh -ic 'eval "$QS_CMD"; s=$?; if [ $s -ne 0 ]; then printf "\n[exit %s] press any key" "$s"; read -rs -k 1; fi' >/dev/null 2>&1 </dev/null &
  exit 0
fi
f=$(mktemp)
setsid -w zsh -c "$QS_CMD" >"$f" 2>&1 </dev/null &
pid=$!
for i in $(seq 1 15); do kill -0 $pid 2>/dev/null || break; sleep 0.1; done
if kill -0 $pid 2>/dev/null; then rm -f "$f"; exit 0; fi
head -c 600 "$f"; rm -f "$f"
