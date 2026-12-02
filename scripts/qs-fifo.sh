#!/usr/bin/env bash
# qs-fifo.sh <name> [old path] - creates the command FIFO $XDG_RUNTIME_DIR/qs-shell/<name> (folder 700, FIFO 600: only
# you can read or write it) and prints every line written to it. The shell runs it once per FIFO.
# [old path]: the former place in /tmp. A link to the new FIFO is left there, so existing keybinds keep working.
dir="${XDG_RUNTIME_DIR:-$HOME/.cache}/qs-shell"
umask 077
mkdir -p "$dir" && chmod 700 "$dir" || exit 1
fifo="$dir/$1"
rm -f "$fifo"
mkfifo -m 600 "$fifo" || exit 1
if [ -n "${2:-}" ]; then
    # /tmp is shared: if someone else owns that name, rm and ln fail and the old path is simply not offered
    rm -f "$2" 2>/dev/null
    ln -s "$fifo" "$2" 2>/dev/null
fi
exec stdbuf -oL tail -f "$fifo"
