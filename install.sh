#!/usr/bin/env bash
# install.sh - downloads this Quickshell config from GitHub, installs what it needs, puts it in place and starts it.
#
#   ./install.sh                 interactive: asks before every step
#   ./install.sh --yes           no questions (installs everything it can; no Aula keyboard unless --aula is given)
#   ./install.sh --aula          you have an Aula F75 Max keyboard: install aula-rgb, its udev rule and switch the feature on
#   ./install.sh --no-aula       you do not: the config is installed with every trace of that keyboard removed
#   ./install.sh --repo <url>    git repository to download from      (or QS_REPO=<url>)
#   ./install.sh --branch <name> branch or tag to download
#   ./install.sh --local         do not download: install the files next to this script
#   ./install.sh --dry-run       only shows what it would do
#   ./install.sh --check         only checks which programs are missing, changes nothing
#   ./install.sh --no-deps       do not install packages
#   ./install.sh --no-copy       only install the packages (nothing is downloaded or copied)
#   ./install.sh --no-fetch      do not build "fetch" (the logo in the control center / lock screen / widget)
#   ./install.sh --no-start      do not start the shell at the end
#
# It downloads the config, builds the screensaver shader (its GLSL source is kept in this script, see write_gradtext_frag; needs qsb - found
# automatically), copies it to ~/.config/quickshell (an existing folder is moved aside first, never deleted) and builds fetch.
# It does NOT install any font: the shell's icons need the JetBrainsMono Nerd Font.
#
# Arch (and Arch based: CachyOS, EndeavourOS, Manjaro ...): everything is automatic (pacman + an AUR helper).
# Debian / Ubuntu / Fedora / openSUSE: the packages that exist are installed, the rest (quickshell, awww, matugen)
# is listed with where to get it. Any other distro: the list is printed.
#
# Test overrides: QS_OS_RELEASE=<file> (instead of /etc/os-release), QS_TARGET=<dir> (instead of ~/.config/quickshell).

set -uo pipefail

# >>> CHANGE THIS to your repository before you publish
DEFAULT_REPO="https://github.com/ERDQ/qshell.git"

SELF="${BASH_SOURCE[0]:-}"                       # empty when the script is piped into bash
SRC_DIR=""
[ -n "$SELF" ] && [ -f "$SELF" ] && SRC_DIR="$(cd "$(dirname "$SELF")" && pwd)"
TARGET="${QS_TARGET:-$HOME/.config/quickshell}"
OSREL="${QS_OS_RELEASE:-/etc/os-release}"
REPO="${QS_REPO:-$DEFAULT_REPO}"
BRANCH=""

YES=0; DRY=0; CHECK=0; NO_DEPS=0; NO_COPY=0; NO_FETCH=0; NO_START=0; LOCAL=0; AULA=""
while [ $# -gt 0 ]; do
    case "$1" in
        -y|--yes) YES=1 ;;
        -n|--dry-run) DRY=1 ;;
        --check) CHECK=1 ;;
        --no-deps) NO_DEPS=1 ;;
        --no-copy) NO_COPY=1 ;;
        --no-fetch) NO_FETCH=1 ;;
        --no-start) NO_START=1 ;;
        --local) LOCAL=1 ;;
        --aula) AULA=1 ;;
        --no-aula) AULA=0 ;;
        --repo) [ $# -ge 2 ] || { echo "--repo needs a url"; exit 2; }; REPO="$2"; shift ;;
        --branch) [ $# -ge 2 ] || { echo "--branch needs a name"; exit 2; }; BRANCH="$2"; shift ;;
        -h|--help) [ -n "$SRC_DIR" ] && sed -n '2,/^# Test overrides/p' "$SELF" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown option: $1 (see --help)"; exit 2 ;;
    esac
    shift
done

# ------------------------------------------------------------------ output helpers
if [ -t 1 ]; then B=$'\e[1m'; G=$'\e[32m'; Y=$'\e[33m'; R=$'\e[31m'; C=$'\e[36m'; N=$'\e[0m'; else B=; G=; Y=; R=; C=; N=; fi
info() { printf '%s==>%s %s\n' "$C$B" "$N" "$*"; }
ok()   { printf '  %s✔%s %s\n' "$G" "$N" "$*"; }
warn() { printf '  %s!%s %s\n' "$Y" "$N" "$*"; }
err()  { printf '  %s✘%s %s\n' "$R" "$N" "$*"; }

MISSING_MANUAL=()          # things the script could not install: shown at the end

ask() {                    # ask "question" -> 0 = yes
    [ "$YES" = 1 ] && return 0
    local r; read -r -p "$1 [Y/n] " r </dev/tty || return 0
    case "$r" in n|N|no|NO) return 1 ;; *) return 0 ;; esac
}

ask_no() {                 # like ask, but the default is NO
    [ "$YES" = 1 ] && return 1
    local r; read -r -p "$1 [y/N] " r </dev/tty || return 1
    case "$r" in y|Y|yes|YES) return 0 ;; *) return 1 ;; esac
}

run() {                    # run <command...>: prints it, runs it unless --dry-run
    printf '  %s$%s %s\n' "$B" "$N" "$*"
    [ "$DRY" = 1 ] && return 0
    "$@"
}

have() { command -v "$1" >/dev/null 2>&1; }

# ------------------------------------------------------------------ distro
ID=""; ID_LIKE=""
if [ -r "$OSREL" ]; then
    # shellcheck disable=SC1090
    . "$OSREL"
fi
FAMILY="unknown"
for t in $ID $ID_LIKE; do
    case "$t" in
        arch|cachyos|endeavouros|manjaro|garuda|artix|arcolinux) FAMILY=arch; break ;;
        debian|ubuntu|linuxmint|pop|neon|raspbian) FAMILY=debian; break ;;
        fedora|nobara|rhel|centos|rocky|almalinux) FAMILY=fedora; break ;;
        opensuse*|suse|sles) FAMILY=suse; break ;;
    esac
done

SUDO=""
if [ "$(id -u)" != 0 ]; then
    if have sudo; then SUDO="sudo"; elif have doas; then SUDO="doas"; fi
fi

# ------------------------------------------------------------------ what is needed
# command : why. "req" = the shell needs it, "opt" = a feature needs it.
CHECKS=(
    "req git        downloads the config"
    "req quickshell the shell itself (Qt 6.5+)"
    "req hyprctl    Hyprland (workspaces, windows, borders)"
    "req playerctl  media keys / what the island plays"
    "req wpctl      volume (wireplumber)"
    "req pactl      volume events (libpulse / pipewire-pulse)"
    "req brightnessctl  screen brightness"
    "req nmcli      Wi-Fi (NetworkManager)"
    "req bluetoothctl   Bluetooth"
    "req notify-send    notifications from scripts (libnotify)"
    "req wl-copy    clipboard (wl-clipboard)"
    "req matugen    colours from the wallpaper"
    "req awww       wallpaper daemon (animated wallpaper changes)"
    "req python3    web search / helpers"
    "req curl       downloads"
    "opt mpv        Navidrome player (server mode)"
    "opt ffmpeg     wallpaper previews"
    "opt mpvpaper   mp4 wallpapers in their own process (keeps the shell small; AUR: mpvpaper)"
    "opt neowall     GLSL / Shadertoy shader wallpapers (AUR: neowall-git)"
    "opt magick     shader previews + accent colour without matugen (ImageMagick)"
    "opt secret-tool Navidrome password in the system keyring (Arch: libsecret, Debian: libsecret-tools; needs a keyring such as gnome-keyring or KWallet)"
    "opt cava       audio visualizer widget"
    "opt jq         JSON helpers"
    "opt kitty      terminal colours follow the wallpaper"
    "opt blueman-manager  Bluetooth manager button"
    "opt script     fetch logo (util-linux)"
    "opt fetch      3D logo in the control center / lock screen / widget (github.com/areofyl/fetch)"
    "opt fastfetch  gives fetch your distro logo"
)

check_programs() {
    local line kind cmd missing_req=0
    for line in "${CHECKS[@]}"; do
        kind="${line%% *}"; line="${line#* }"
        cmd="${line%% *}"; line="${line#"$cmd"}"; line="${line#"${line%%[![:space:]]*}"}"
        if have "$cmd"; then ok "$cmd"
        elif [ "$kind" = req ]; then err "$cmd  - $line"; missing_req=1
        else warn "$cmd  (optional) - $line"; fi
    done
    if have fc-list; then
        if fc-list 2>/dev/null | grep -qi "JetBrainsMono Nerd"; then ok "JetBrainsMono Nerd Font"
        else warn "JetBrainsMono Nerd Font not found (optional but the icons need it: install it yourself, the installer does not)"; fi
    fi
    if find_qsb >/dev/null 2>&1; then ok "qsb (shader baker)"; else warn "qsb not found (optional: only needed to rebuild the lock screen shader)"; fi
    local qt; qt="$(pkg-config --modversion Qt6Core 2>/dev/null || true)"
    if [ -n "$qt" ]; then
        if [ "$(printf '%s\n6.5\n' "$qt" | sort -V | head -n1)" = "6.5" ]; then ok "Qt $qt"
        else err "Qt $qt is too old: the shell needs Qt 6.5 or newer (MultiEffect)"; fi
    fi
    return "$missing_req"
}

# ------------------------------------------------------------------ packages
# package names per family (a name that does not exist on your distro is skipped with a warning)
ARCH_PKGS=(hyprland quickshell playerctl wireplumber libpulse brightnessctl networkmanager bluez bluez-utils blueman jq mpv ffmpeg cava kitty
           wl-clipboard libnotify python curl git base-devel util-linux fontconfig pacman-contrib fastfetch
           libsecret awww matugen)
DEBIAN_PKGS=(playerctl wireplumber pulseaudio-utils brightnessctl network-manager bluez blueman jq mpv ffmpeg cava kitty wl-clipboard
             libnotify-bin python3 curl git make gcc fontconfig fastfetch pkg-config libsecret-tools)
FEDORA_PKGS=(playerctl wireplumber pulseaudio-utils brightnessctl NetworkManager bluez blueman jq mpv ffmpeg-free cava kitty wl-clipboard
             libnotify python3 curl git make gcc fontconfig fastfetch pkgconf-pkg-config libsecret)
SUSE_PKGS=(playerctl wireplumber pulseaudio-utils brightnessctl NetworkManager bluez blueman jq mpv ffmpeg cava kitty wl-clipboard
           libnotify-tools python3 curl git make gcc fontconfig fastfetch pkg-config libsecret-tools)

install_arch() {
    info "Arch: installing packages"
    local helper=""
    have paru && helper=paru
    have yay && helper=yay
    local repo=() aur=() p
    for p in "${ARCH_PKGS[@]}"; do
        if pacman -Si "$p" >/dev/null 2>&1 || pacman -Sg "$p" >/dev/null 2>&1; then repo+=("$p"); else aur+=("$p"); fi
    done
    [ ${#repo[@]} -gt 0 ] && run $SUDO pacman -S --needed --noconfirm "${repo[@]}" || warn "pacman reported a problem (see above)"
    if [ ${#aur[@]} -gt 0 ]; then
        if [ -z "$helper" ]; then
            warn "not in the official repos: ${aur[*]}  -> they come from the AUR, which needs an AUR helper"
            if ask "Install yay (AUR helper) now?"; then
                local d; d="$(mktemp -d)"
                run git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$d/yay-bin" \
                    && (cd "$d/yay-bin" && run makepkg -si --noconfirm) && have yay && helper=yay
                rm -rf "$d"
            fi
        fi
        if [ -n "$helper" ]; then
            local a
            for a in "${aur[@]}"; do run "$helper" -S --needed --noconfirm "$a" || MISSING_MANUAL+=("$a (AUR)"); done
        else
            for p in "${aur[@]}"; do MISSING_MANUAL+=("$p (AUR)"); done
        fi
    fi
}

install_each() {           # install_each <install command...> -- <packages...>   (one by one: a missing name does not stop the rest)
    local cmd=() p
    while [ "$1" != "--" ]; do cmd+=("$1"); shift; done
    shift
    for p in "$@"; do run "${cmd[@]}" "$p" || warn "$p could not be installed (maybe it has another name on this distro)"; done
}

install_debian() {
    info "Debian / Ubuntu: installing packages"
    run $SUDO apt-get update
    install_each $SUDO apt-get install -y -- "${DEBIAN_PKGS[@]}"
    MISSING_MANUAL+=("quickshell  -> https://quickshell.org (build from source, needs Qt 6.5+)"
                     "awww        -> https://codeberg.org/LGFae/awww (cargo build)"
                     "matugen     -> cargo install matugen   (or https://github.com/InioX/matugen/releases)")
}

install_fedora() {
    info "Fedora: installing packages"
    install_each $SUDO dnf install -y -- "${FEDORA_PKGS[@]}"
    if ! have quickshell && ask "Enable the quickshell COPR (errornointernet/quickshell) and install it?"; then
        run $SUDO dnf copr enable -y errornointernet/quickshell && run $SUDO dnf install -y quickshell
    fi
    MISSING_MANUAL+=("awww    -> https://codeberg.org/LGFae/awww (cargo build)"
                     "matugen -> cargo install matugen   (or https://github.com/InioX/matugen/releases)")
}

install_suse() {
    info "openSUSE: installing packages"
    install_each $SUDO zypper --non-interactive install -- "${SUSE_PKGS[@]}"
    MISSING_MANUAL+=("quickshell -> https://quickshell.org (build from source, needs Qt 6.5+)"
                     "awww       -> https://codeberg.org/LGFae/awww (cargo build)"
                     "matugen    -> cargo install matugen")
}

# matugen can also be built with cargo when no package exists
try_cargo_matugen() {
    have matugen && return 0
    have cargo || return 1
    ask "Build matugen with cargo (takes a few minutes)?" || return 1
    run cargo install matugen
}

# ------------------------------------------------------------------ fetch (the 3D logo)
install_fetch() {
    # areofyl's fetch has a help text that mentions --no-info (other programs are also called "fetch")
    local f
    for f in "$(command -v fetch 2>/dev/null)" "$HOME/.local/bin/fetch"; do
        [ -n "$f" ] && [ -x "$f" ] && "$f" --help 2>&1 | grep -q -- "--no-info" && { ok "fetch is installed ($f)"; return 0; }
    done
    info "fetch (3D distro logo)"
    if [ "$FAMILY" = arch ] && have yay; then
        ask "Install fetch from the AUR (fetch-git)?" && run yay -S --needed --noconfirm fetch-git && return 0
    fi
    if ! { have git && have make && have gcc; }; then
        warn "building fetch needs git, make and gcc"; MISSING_MANUAL+=("fetch -> git clone https://github.com/areofyl/fetch && cd fetch && make && PREFIX=\$HOME/.local make install"); return 1
    fi
    ask "Build fetch from source and install it to ~/.local/bin?" || return 1
    if [ "$DRY" = 1 ]; then
        run git clone --depth 1 https://github.com/areofyl/fetch /tmp/fetch-build
        run make -C /tmp/fetch-build
        run env PREFIX="$HOME/.local" make -C /tmp/fetch-build install
        return 0
    fi
    local d; d="$(mktemp -d)"
    git clone --depth 1 https://github.com/areofyl/fetch "$d/fetch" \
        && make -C "$d/fetch" \
        && PREFIX="$HOME/.local" make -C "$d/fetch" install \
        && ok "fetch installed to ~/.local/bin/fetch" \
        || { err "building fetch failed"; MISSING_MANUAL+=("fetch -> see https://github.com/areofyl/fetch"); }
    rm -rf "$d"
    case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) warn "$HOME/.local/bin is not in your PATH (the shell finds fetch there anyway)";; esac
}

# ------------------------------------------------------------------ screensaver shader (qsb)
# qsb (Qt Shader Baker) turns the GLSL source below (write_gradtext_frag; it used to be the file gradtext.frag) into gradtext.frag.qsb. It lives in Qt's own bin folder, which is often not in PATH:
# it is searched for in the usual places, so nothing has to be added to ~/.zshrc / ~/.bashrc.
find_qsb() {
    local c d
    for c in qsb qsb6; do have "$c" && { command -v "$c"; return 0; }; done
    for d in /usr/lib/qt6/bin /usr/lib64/qt6/bin /usr/lib/x86_64-linux-gnu/qt6/bin /usr/lib/aarch64-linux-gnu/qt6/bin /usr/libexec/qt6 \
             /usr/lib/qt/bin /usr/lib64/qt/bin /opt/qt6/bin /opt/Qt/6*/gcc_64/bin; do
        [ -x "$d/qsb" ] && { echo "$d/qsb"; return 0; }
    done
    for c in qmake6 qtpaths6 qmake; do
        if have "$c"; then
            d="$("$c" -query QT_HOST_BINS 2>/dev/null)"
            [ -n "$d" ] && [ -x "$d/qsb" ] && { echo "$d/qsb"; return 0; }
        fi
    done
    return 1
}

install_qsb() {            # the package that contains qsb, per distro
    info "qsb (Qt Shader Baker) for the lock screen shader"
    case "$FAMILY" in
        arch)   run $SUDO pacman -S --needed --noconfirm qt6-shadertools ;;
        debian) run $SUDO apt-get install -y qt6-shader-baker ;;
        fedora) run $SUDO dnf install -y qt6-qtshadertools ;;
        suse)   run $SUDO zypper --non-interactive install qt6-shadertools || run $SUDO zypper --non-interactive install qt6-shadertools-devel ;;
        *)      return 1 ;;
    esac
}

# the shader of the screensaver clock (gradtext.frag): fills the digits with a vertical 3-stop gradient
write_gradtext_frag() {    # write_gradtext_frag <file>
    cat > "$1" <<'GLSL'
#version 440
// gradtext.frag - fills the digits with a vertical 3-stop gradient.
// The digit item (white text, native anti-aliased rendering) is the source; its ALPHA is multiplied by the gradient,
// so the edge keeps the text renderer's own anti-aliasing (no threshold, no feather, no dark fringe).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 cTop;
    vec4 cMid;
    vec4 cBottom;
    float midPos;
};
layout(binding = 1) uniform sampler2D src;

void main() {
    float a = texture(src, qt_TexCoord0).a;
    float y = clamp(qt_TexCoord0.y, 0.0, 1.0);
    vec3 c = (y < midPos)
        ? mix(cTop.rgb, cMid.rgb, y / midPos)
        : mix(cMid.rgb, cBottom.rgb, (y - midPos) / (1.0 - midPos));
    fragColor = vec4(c * a, a) * qt_Opacity;   // premultiplied alpha
}
GLSL
}

build_shader() {           # build_shader <dir that gets gradtext.frag.qsb>
    local dir="$1" qsb tmp
    info "Screensaver shader (gradtext.frag.qsb)"
    if ! qsb="$(find_qsb)"; then
        if [ "$NO_DEPS" = 0 ] && ask "qsb was not found. Install it (Qt Shader Baker)?"; then
            install_qsb
            if ! qsb="$(find_qsb)"; then qsb=""; [ "$DRY" = 1 ] && qsb="qsb"; fi
        fi
    fi
    if [ -z "${qsb:-}" ]; then
        warn "qsb not found: the ready-made gradtext.frag.qsb that comes with the config is used (it normally works; rebuild it with this script if the screensaver clock is missing)"
        return 0
    fi
    ok "qsb: $qsb"
    if [ "$DRY" = 1 ]; then
        echo "  \$ qsb --glsl \"100 es,120,150\" --hlsl 50 --msl 12 -o $dir/gradtext.frag.qsb gradtext.frag   (GLSL source: write_gradtext_frag in this script)"
        return 0
    fi
    tmp="$(mktemp -d)"; write_gradtext_frag "$tmp/gradtext.frag"
    if ( cd "$tmp" && "$qsb" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$dir/gradtext.frag.qsb" gradtext.frag ); then
        ok "gradtext.frag.qsb built"
    else
        err "qsb failed: the ready-made gradtext.frag.qsb stays in use"
    fi
    rm -rf "$tmp"
}

# ------------------------------------------------------------------ Aula F75 Max keyboard
AULA_RULE='# Aula F75 Max wired keyboard and 2.4G receiver (from github.com/VitalyArt/Aula-F75-Max-Driver).
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="0c45", ATTRS{idProduct}=="800a", MODE="0666", TAG+="uaccess"
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="05ac", ATTRS{idProduct}=="024f", MODE="0666", TAG+="uaccess"'

choose_aula() {
    [ -n "$AULA" ] && return 0
    AULA=0
    [ "$YES" = 1 ] && return 0
    local q="Do you have an Aula F75 Max keyboard?" r=""
    case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in tr*) q="Aula F75 Max klavyen var mı?" ;; esac
    read -r -p "$q [y/N] " r </dev/tty || r=""
    case "$r" in y|Y|yes|YES|e|E|evet|EVET) AULA=1 ;; esac
}

# Removes everything that belongs to the keyboard from a downloaded copy. In the sources:
#   // >>> aula ... // <<< aula     the lines between (and the markers) are dropped
#   some code   // aula             the line is dropped
#   some code   // aula-or: other   the line becomes "other"
strip_aula() {             # strip_aula <dir>
    local dir="$1" f
    rm -f "$dir/modules/ModKeyboard.qml" "$dir/windows/config/CfgKbColors.qml" "$dir/scripts/aula-rgb" "$dir/README.md" "$dir/CHANGELOG.md" "$dir/install.sh"
    rm -rf "$dir/docs" "$dir/tests" "$dir/.github"
    while IFS= read -r -d '' f; do
        awk '
            /^[[:space:]]*\/\/ >>> aula[[:space:]]*$/ { skip = 1; next }
            /^[[:space:]]*\/\/ <<< aula[[:space:]]*$/ { skip = 0; next }
            skip { next }
            /\/\/ aula-or: / { match($0, /^[[:space:]]*/); pad = substr($0, 1, RLENGTH); sub(/^.*\/\/ aula-or: /, ""); print pad $0; next }
            /\/\/ aula[[:space:]]*$/ { next }
            { print }
            END { if (skip) exit 1 }
        ' "$f" > "$f.tmp" && mv -f "$f.tmp" "$f" || { err "could not remove the keyboard parts from ${f#"$dir"/}"; return 1; }
    done < <(find "$dir" -name '*.qml' -print0)
    if grep -rqE 'ModKeyboard|CfgKbColors|aula-rgb|kbEnabled|kbBattery|kbModeList' "$dir"; then
        err "keyboard parts are left in the downloaded copy: nothing was installed"; return 1
    fi
    ok "installed without anything for the Aula keyboard"
}

install_aula() {           # install_aula <downloaded dir>
    info "aula-rgb -> ~/.local/bin"
    run mkdir -p "$HOME/.local/bin"
    run install -m 755 "$1/scripts/aula-rgb" "$HOME/.local/bin/aula-rgb"
    have python3 || warn "aula-rgb needs python3"
    if ask "Install the udev rule that lets you talk to the Aula F75 Max dongle (needs sudo)?"; then
        local tmp; tmp="$(mktemp)"; printf '%s\n' "$AULA_RULE" > "$tmp"
        run $SUDO install -m 0644 "$tmp" /etc/udev/rules.d/60-aula-f75-max.rules \
            && run $SUDO udevadm control --reload-rules && run $SUDO udevadm trigger \
            && ok "udev rule installed: replug the keyboard / dongle once" \
            || MISSING_MANUAL+=("udev rule for the Aula F75 Max (run the installer again with --aula)")
        rm -f "$tmp"
    fi
    # switch the feature on in the shell's settings file (Config > Extras)
    local cfg="${XDG_CONFIG_HOME:-$HOME/.config}/qs-shell/config"
    if [ "$DRY" = 1 ]; then echo "  \$ set kbenabled=1 in $cfg"; return 0; fi
    ( umask 077; mkdir -p "$(dirname "$cfg")"; touch "$cfg" )
    if grep -q '^kbenabled=' "$cfg"; then sed -i 's/^kbenabled=.*/kbenabled=1/' "$cfg"; else echo "kbenabled=1" >> "$cfg"; fi
    chmod 600 "$cfg"
    ok "keyboard RGB switched on"
}

# ------------------------------------------------------------------ download
WORK=""
cleanup() { [ -n "$WORK" ] && rm -rf "$WORK"; }
trap cleanup EXIT

get_source() {             # fills $WORK/config with a clean copy of the config
    if [ "$LOCAL" = 0 ] && [[ "$REPO" == *"/KULL""ANICI/"* ]]; then      # the untouched placeholder
        err "no repository set: give one with --repo <url> (or set DEFAULT_REPO at the top of install.sh), or use --local"; return 1
    fi
    if [ "$LOCAL" = 1 ] && [ ! -f "$SRC_DIR/shell.qml" ]; then err "--local: there is no shell.qml next to this script"; return 1; fi
    if [ "$DRY" = 1 ]; then
        if [ "$LOCAL" = 1 ]; then echo "  \$ copy $SRC_DIR"; else echo "  \$ git clone --depth 1 ${BRANCH:+--branch $BRANCH }$REPO"; fi
        return 0
    fi
    WORK="$(mktemp -d)" || return 1
    if [ "$LOCAL" = 1 ]; then
        mkdir -p "$WORK/config" && cp -a "$SRC_DIR"/. "$WORK/config"/ || return 1
    else
        have git || { err "git is needed to download the config"; return 1; }
        run git clone --depth 1 ${BRANCH:+--branch "$BRANCH"} -- "$REPO" "$WORK/config" || { err "download failed"; return 1; }
    fi
    [ -f "$WORK/config/shell.qml" ] || { err "that is not this config (no shell.qml)"; return 1; }
    rm -rf "$WORK/config/.git"
    find "$WORK/config" -name '*.save' -delete
}

# ------------------------------------------------------------------ config
deploy_config() {
    info "Config -> $TARGET"
    if [ -e "$TARGET" ] && [ -n "$(ls -A "$TARGET" 2>/dev/null)" ]; then
        local bak; bak="$TARGET.bak-$(date +%Y%m%d-%H%M%S)"
        ask "$TARGET exists. Move it to $bak and install the new config?" || { warn "config not installed"; return 1; }
        run mv "$TARGET" "$bak" || return 1
    fi
    run mkdir -p "$TARGET" || return 1
    [ "$DRY" = 1 ] && return 0
    cp -a "$WORK/config"/. "$TARGET"/ || return 1
    [ -f "$TARGET/install.sh" ] && chmod +x "$TARGET/install.sh"
    ok "config copied"
}

shell_hook() {
    local rc line="source $TARGET/scripts/qs-longcmd.sh"
    case "${SHELL##*/}" in bash) rc="$HOME/.bashrc" ;; zsh) rc="$HOME/.zshrc" ;; *) return 0 ;; esac
    grep -qsF "qs-longcmd.sh" "$rc" && return 0
    if ask "Add the 'long command finished' notification to $rc?"; then
        [ "$DRY" = 1 ] && echo "  \$ echo '$line' >> $rc" || printf '\n# Quickshell: notify when a long command finishes\n%s\n' "$line" >> "$rc"
    fi
}

start_shell() {
    [ "$NO_START" = 1 ] && return 0
    info "Starting the shell"
    if ! have quickshell; then warn "quickshell is not installed: the shell was not started"; return 1; fi
    if [ -z "${WAYLAND_DISPLAY:-}" ] || [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
        warn "no running Hyprland session found: log into Hyprland and run:  quickshell -d -p $TARGET"; return 0
    fi
    if [ "$DRY" = 0 ]; then quickshell kill -p "$TARGET" >/dev/null 2>&1; fi
    run quickshell -d -p "$TARGET" && ok "the shell is running" || { err "quickshell did not start (see: quickshell log -p $TARGET)"; return 1; }
}

# ------------------------------------------------------------------ main
printf '%sQuickshell config installer%s  (%s, family: %s)\n' "$B" "$N" "${ID:-unknown}" "$FAMILY"
[ "$DRY" = 1 ] && warn "dry run: nothing is changed"

if [ "$CHECK" = 1 ]; then
    info "Checking programs"; check_programs; exit $?
fi

if [ "$NO_DEPS" = 0 ]; then
    if [ -z "$SUDO" ] && [ "$(id -u)" != 0 ] && [ "$DRY" = 0 ]; then
        err "root rights are needed to install packages (sudo or doas not found). Use --no-deps to only copy the config."; exit 1
    fi
    case "$FAMILY" in
        arch)   ask "Install the packages with pacman / the AUR?" && install_arch ;;
        debian) ask "Install the packages with apt?" && install_debian ;;
        fedora) ask "Install the packages with dnf?" && install_fedora ;;
        suse)   ask "Install the packages with zypper?" && install_suse ;;
        *)      warn "unknown distro: install these yourself:"
                printf '    %s\n' "${ARCH_PKGS[@]}"
                MISSING_MANUAL+=("all packages above (names are the Arch ones)") ;;
    esac
    have hyprctl || MISSING_MANUAL+=("hyprland  -> https://wiki.hypr.land/Getting-Started/Installation/")
    have matugen || try_cargo_matugen || true
    [ "$NO_FETCH" = 0 ] && install_fetch
fi

INSTALLED=0
if [ "$NO_COPY" = 0 ]; then
    choose_aula
    info "Downloading the config"
    get_source || exit 1
    if [ "$AULA" = 0 ] && [ "$DRY" = 0 ]; then strip_aula "$WORK/config" || exit 1; fi
    if deploy_config; then
        INSTALLED=1
        shell_hook
        build_shader "$TARGET/shaders"
        [ "$AULA" = 1 ] && install_aula "${WORK:+$WORK/config}"
    fi
fi

echo
info "Check"
check_programs; REQ_OK=$?

if [ ${#MISSING_MANUAL[@]} -gt 0 ]; then
    echo
    warn "These could not be installed automatically:"
    for m in "${MISSING_MANUAL[@]}"; do printf '    - %s\n' "$m"; done
fi

if [ "$INSTALLED" = 1 ]; then echo; start_shell; fi

echo
info "Next"
cat <<TXT
  1. Start it with Hyprland: add  exec-once = quickshell  to your Hyprland config
  2. Settings:               open the control center (the island) -> Config. Server mode (Navidrome, Server tab) is OFF by default:
                             Config > Connections.
  3. Keybinds (optional):    echo MEDIA_TOGGLE > /tmp/qs_fifo        play / pause
                             echo TOGGLE > /tmp/qs_lock_fifo         lock / unlock
TXT
[ "$REQ_OK" = 0 ] || warn "some required programs are missing (see the list above): the shell may not work completely."
exit 0
