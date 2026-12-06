#!/usr/bin/env bash
# gamemode-fx.sh off|on|resnap - used by services/GameModeService.qml
#   off    : remember the current Hyprland values (once), then turn blur, shadow, animations, hyprglass and hyprslide off
#   on     : put the remembered values back (nothing to do if nothing was remembered)
#   resnap : Hyprland reloaded its config while the effects were off: forget the old values, remember the new ones, turn off again
state="${XDG_RUNTIME_DIR:-/tmp}/qs-gamemode-fx"
opts="animations:enabled decoration:blur:enabled decoration:shadow:enabled plugin:hyprglass:enabled plugin:hyprslide:enabled"

get() {   # prints true / false / none (option does not exist, e.g. plugin not loaded)
    local v
    v=$(hyprctl getoption "$1" -j 2>/dev/null | jq -r 'if has("bool") then .bool elif has("int") then (.int != 0) else "none" end' 2>/dev/null)
    echo "${v:-none}"
}

# Lua for hl.config(): option path a:b:c -> a = { b = { c = val } }
lua_set() {   # $1 = option, $2 = true/false
    local IFS=':'; local parts=($1); local s="$2" i
    for ((i = ${#parts[@]} - 1; i >= 0; i--)); do s="${parts[$i]} = { $s }"; done
    # innermost "c = { true }" -> "c = true"
    echo "$s" | sed -E 's/\{ (true|false) \}/\1/'
}

apply() {   # $1 = file with "option value" lines
    local body="" o v
    while read -r o v; do
        [ "$v" = "none" ] && continue
        body+="hl.config({ $(lua_set "$o" "$v") }); "
    done < "$1"
    [ -n "$body" ] && hyprctl eval "$body" >/dev/null
}

case "$1" in
    resnap) rm -f "$state"; exec "$0" off ;;
    off)
        if [ ! -s "$state" ]; then
            tmp="$state.tmp"; : > "$tmp"
            for o in $opts; do echo "$o $(get "$o")" >> "$tmp"; done
            mv "$tmp" "$state"
        fi
        offf="$state.off"; : > "$offf"
        for o in $opts; do echo "$o false" >> "$offf"; done
        # options that do not exist are skipped: keep "none" from the snapshot
        while read -r o v; do [ "$v" = "none" ] && sed -i "s|^$o false\$|$o none|" "$offf"; done < "$state"
        apply "$offf"; rm -f "$offf"
        ;;
    on)
        [ -s "$state" ] || exit 0
        apply "$state"; rm -f "$state"
        ;;
    *) echo "usage: $0 off|on|resnap" >&2; exit 2 ;;
esac
