#!/usr/bin/env bash
# Behaviour test: runs a COPY of the shell in a private virtual compositor and checks what it does.
#   bash tests/behaviour.sh        needs quickshell and kwin_wayland or sway
# Isolated on purpose: its own HOME and runtime folder, no D-Bus, and a PATH that holds only harmless tools,
# so nothing on the real system is changed (no volume, no wallpaper, no processes killed).
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d /tmp/qsb.XXXXXX)" || exit 1
COMP=""
trap '[ -n "$COMP" ] && kill "$COMP" 2>/dev/null; rm -rf "$TMP"' EXIT
mkdir -p "$TMP/home" "$TMP/run" "$TMP/tmp" "$TMP/bin" "$TMP/cfg"
chmod 700 "$TMP/run"
for t in timeout bash cat chmod mkdir mkfifo mktemp mv rm ln stdbuf tail head grep sed awk sort tr cut stat sleep printf env dirname basename; do
    p="$(command -v "$t")" && ln -s "$p" "$TMP/bin/$t"
done
cp -a "$ROOT"/. "$TMP/cfg/"; rm -rf "$TMP/cfg/.git"
# a pretend nvidia-smi: one sample, then one every 2 s (like -l 2)
printf '%s\n' '#!/usr/bin/env bash' 'while :; do echo "42, 55.4, 2048, 8192"; case " $* " in *" -l "*) sleep 2 ;; *) exit 0 ;; esac; done' > "$TMP/bin/nvidia-smi"
chmod +x "$TMP/bin/nvidia-smi"
find "$TMP/cfg" -name '*.qml' -exec sed -i "s#/tmp/#$TMP/tmp/#g" {} +
{
    printf 'import Quickshell.Io\nimport qs.data\n'
    sed '$d' "$ROOT/shell.qml"
    cat "$ROOT/tests/behaviour.qml.part"
} > "$TMP/cfg/shell.qml"

QS="$(command -v quickshell)" || { echo "quickshell is not installed"; exit 1; }
ISOLATED=(env -i HOME="$TMP/home" XDG_RUNTIME_DIR="$TMP/run" LANG=C.UTF-8 DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent)
if command -v kwin_wayland >/dev/null; then
    "${ISOLATED[@]}" PATH=/usr/bin kwin_wayland --virtual --socket qs-test --no-lockscreen --no-global-shortcuts > "$TMP/comp.log" 2>&1 &
    COMP=$!; SOCKET=qs-test
elif command -v sway >/dev/null; then
    : > "$TMP/sway.conf"
    "${ISOLATED[@]}" PATH=/usr/bin WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 sway -c "$TMP/sway.conf" > "$TMP/comp.log" 2>&1 &
    COMP=$!; SOCKET=wayland-1
else
    echo "needs kwin_wayland or sway"; exit 1
fi
for _ in $(seq 100); do [ -S "$TMP/run/$SOCKET" ] && break; sleep 0.1; done
[ -S "$TMP/run/$SOCKET" ] || { echo "the virtual compositor did not start"; tail -20 "$TMP/comp.log"; exit 1; }

"${ISOLATED[@]}" PATH="$TMP/bin" WAYLAND_DISPLAY="$SOCKET" QT_QPA_PLATFORM=wayland \
    timeout 60 "$QS" -p "$TMP/cfg" > "$TMP/raw.log" 2>&1 &
RUN=$!
for _ in $(seq 600); do grep -q 'T DONE' "$TMP/raw.log" 2>/dev/null && break; kill -0 "$RUN" 2>/dev/null || break; sleep 0.1; done
kill "$RUN" 2>/dev/null; wait "$RUN" 2>/dev/null
sed 's/\x1b\[[0-9;]*m//g' "$TMP/raw.log" > "$TMP/log"

FAIL=0
grep -o 'T ok .*\|T FAIL .*' "$TMP/log" | sed 's/^T //'
grep -q 'T DONE' "$TMP/log" || { echo "FAIL: the test did not finish"; tail -30 "$TMP/log"; FAIL=1; }
grep -q 'T FAIL' "$TMP/log" && FAIL=1
ERRORS="$(grep -E 'TypeError|ReferenceError|Cannot assign|Unable to assign|is not a function|no matching signal|Failed to load' "$TMP/log" | sort | uniq -c | head -20)"
[ -n "$ERRORS" ] && { echo "FAIL: QML errors while running:"; echo "$ERRORS"; FAIL=1; }
[ "$FAIL" = 0 ] && echo "BEHAVIOUR OK ($(grep -c 'T ok ' "$TMP/log") checks)"
exit "$FAIL"
