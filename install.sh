#!/usr/bin/env bash
# install.sh - downloads this Quickshell config from GitHub, installs what it needs, puts it in place and starts it.
#
#   ./install.sh                 interactive: asks before every step
#   ./install.sh --yes           no questions (installs the missing required packages; no Aula keyboard unless --aula is given)
#   ./install.sh --optional      also install the missing optional programs (asked when neither this nor --no-optional is given)
#   ./install.sh --no-optional   only what the shell needs
#   ./install.sh --aula          you have an Aula F75 Max keyboard: install aula-rgb, its udev rule and switch the feature on
#   ./install.sh --no-aula       you do not: the config is installed with every trace of that keyboard removed
#   ./install.sh --laptop        laptop: battery and power profile (installs upower + power-profiles-daemon, switches it on)
#   ./install.sh --no-laptop     no laptop support (asked when neither is given; --yes alone leaves it off)
#   ./install.sh --glass         install the hyprglass Hyprland plugin (hyprpm) and give the island its "glass" (default with --yes)
#   ./install.sh --no-glass      no hyprglass: the island stays opaque (asked when neither is given)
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
# It downloads the config, builds the screensaver shader from shaders/gradtext.frag (needs qsb - found
# automatically), copies it to ~/.config/quickshell (an existing folder is moved aside first, never deleted) and builds fetch.
# It does NOT install any font: the shell's icons need the JetBrainsMono Nerd Font.
# The island's glass is the hyprglass plugin, "glass" preset, not a compositor blur. With --glass the qshell fork
# (github.com/ERDQ/hyprglass: upstream hyprnux/hyprglass + only the island's region AA patch, written with AI) is built with hyprpm and ~/.config/hypr/qs-hyprglass.lua is loaded from hyprland.lua.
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

YES=0; DRY=0; CHECK=0; NO_DEPS=0; NO_COPY=0; NO_FETCH=0; NO_START=0; LOCAL=0; AULA=""; LAPTOP=""; OPTIONAL=""; GLASS=""
while [ $# -gt 0 ]; do
    case "$1" in
        -y|--yes) YES=1 ;;
        -n|--dry-run) DRY=1 ;;
        --check) CHECK=1 ;;
        --no-deps) NO_DEPS=1 ;;
        --optional) OPTIONAL=1 ;;
        --no-optional) OPTIONAL=0 ;;
        --no-copy) NO_COPY=1 ;;
        --no-fetch) NO_FETCH=1 ;;
        --no-start) NO_START=1 ;;
        --local) LOCAL=1 ;;
        --aula) AULA=1 ;;
        --no-aula) AULA=0 ;;
        --laptop) LAPTOP=1 ;;
        --no-laptop) LAPTOP=0 ;;
        --glass) GLASS=1 ;;
        --no-glass) GLASS=0 ;;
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
    "opt upower     battery (laptop support)"
    "opt powerprofilesctl  power profiles (laptop support; power-profiles-daemon)"
    "opt hyprpm     builds the hyprglass plugin: the island's glass (comes with Hyprland)"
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
# "package:command" per family. REQ = the shell needs it, OPT = a feature needs it. Only what is MISSING gets installed:
# a package counts as there when its command exists or the package manager says so (command "-" = ask the package manager only).
ARCH_REQ=(hyprland:Hyprland quickshell:quickshell playerctl:playerctl wireplumber:wpctl libpulse:pactl brightnessctl:brightnessctl
          networkmanager:nmcli bluez:- bluez-utils:bluetoothctl libnotify:notify-send wl-clipboard:wl-copy python:python3 curl:curl git:git
          matugen:matugen awww:awww)
ARCH_OPT=(jq:jq mpv:mpv ffmpeg:ffmpeg cava:cava kitty:kitty blueman:blueman-manager libsecret:secret-tool fastfetch:fastfetch
          pacman-contrib:checkupdates util-linux:script fontconfig:fc-list)
DEBIAN_REQ=(playerctl:playerctl wireplumber:wpctl pulseaudio-utils:pactl brightnessctl:brightnessctl network-manager:nmcli bluez:bluetoothctl
            libnotify-bin:notify-send wl-clipboard:wl-copy python3:python3 curl:curl git:git)
DEBIAN_OPT=(jq:jq mpv:mpv ffmpeg:ffmpeg cava:cava kitty:kitty blueman:blueman-manager libsecret-tools:secret-tool fastfetch:fastfetch fontconfig:fc-list)
FEDORA_REQ=(playerctl:playerctl wireplumber:wpctl pulseaudio-utils:pactl brightnessctl:brightnessctl NetworkManager:nmcli bluez:bluetoothctl
            libnotify:notify-send wl-clipboard:wl-copy python3:python3 curl:curl git:git)
FEDORA_OPT=(jq:jq mpv:mpv ffmpeg-free:ffmpeg cava:cava kitty:kitty blueman:blueman-manager libsecret:secret-tool fastfetch:fastfetch fontconfig:fc-list)
SUSE_REQ=(playerctl:playerctl wireplumber:wpctl pulseaudio-utils:pactl brightnessctl:brightnessctl NetworkManager:nmcli bluez:bluetoothctl
          libnotify-tools:notify-send wl-clipboard:wl-copy python3:python3 curl:curl git:git)
SUSE_OPT=(jq:jq mpv:mpv ffmpeg:ffmpeg cava:cava kitty:kitty blueman:blueman-manager libsecret-tools:secret-tool fastfetch:fastfetch fontconfig:fc-list)

pkg_installed() {          # asks the package manager
    case "$FAMILY" in
        # -T also accepts what only PROVIDES the name: hyprland-git or quickshell-git from the AUR count
        arch)        have pacman && pacman -T "$1" >/dev/null 2>&1 ;;
        debian)      have dpkg-query && dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q 'install ok installed' ;;
        fedora|suse) have rpm && rpm -q --whatprovides "$1" >/dev/null 2>&1 ;;
        *)           return 1 ;;
    esac
}

present() {                # present <package> <command>
    [ "$2" != "-" ] && have "$2" && return 0
    [ "$2" = "Hyprland" ] && { have hyprland || have hyprctl; } && return 0
    pkg_installed "$1"
}

missing_of() {             # missing_of <"package:command"...> -> fills MISSING with the packages that are not there
    local e
    MISSING=()
    for e in "$@"; do present "${e%%:*}" "${e#*:}" || MISSING+=("${e%%:*}"); done
}

report_hyprland() {        # says where an existing Hyprland came from, so it is clear why it is left alone
    local bin pkg=""
    bin="$(command -v Hyprland 2>/dev/null || command -v hyprland 2>/dev/null || command -v hyprctl 2>/dev/null)"
    if [ "$FAMILY" = arch ] && have pacman; then
        [ -n "$bin" ] && pkg="$(pacman -Qqo "$bin" 2>/dev/null)"
        if [ -n "$pkg" ]; then
            if pacman -Qm "$pkg" >/dev/null 2>&1; then ok "Hyprland is already installed: $pkg (from the AUR or built locally) - left as it is"
            else ok "Hyprland is already installed: $pkg (from a pacman repository) - left as it is"; fi
            return 0
        fi
    fi
    if [ -n "$bin" ]; then ok "Hyprland is already installed: $bin (not from a package) - left as it is"; return 0; fi
    pkg_installed hyprland && { ok "Hyprland is already installed - left as it is"; return 0; }
    return 1
}

install_arch() {           # install_arch <packages...>
    local helper=""
    have paru && helper=paru
    have yay && helper=yay
    local repo=() aur=() p
    for p in "$@"; do
        if pacman -Si "$p" >/dev/null 2>&1; then repo+=("$p"); else aur+=("$p"); fi
    done
    if [ ${#repo[@]} -gt 0 ]; then run $SUDO pacman -S --needed --noconfirm "${repo[@]}" || warn "pacman reported a problem (see above)"; fi
    if [ ${#aur[@]} -gt 0 ]; then
        if [ -z "$helper" ]; then
            warn "not in the official repos: ${aur[*]}  -> they come from the AUR, which needs an AUR helper"
            if ask "Install yay (AUR helper) now?"; then
                local d; d="$(mktemp -d)"
                run $SUDO pacman -S --needed --noconfirm base-devel git \
                    && run git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$d/yay-bin" \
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

install_list() {           # install_list <packages...>   with this family's package manager
    case "$FAMILY" in
        arch)   install_arch "$@" ;;
        debian) run $SUDO apt-get update; install_each $SUDO apt-get install -y -- "$@" ;;
        fedora) install_each $SUDO dnf install -y -- "$@" ;;
        suse)   install_each $SUDO zypper --non-interactive install -- "$@" ;;
    esac
}

install_packages() {
    local req opt want=()
    case "$FAMILY" in
        arch)   req=("${ARCH_REQ[@]}");   opt=("${ARCH_OPT[@]}") ;;
        debian) req=("${DEBIAN_REQ[@]}"); opt=("${DEBIAN_OPT[@]}") ;;
        fedora) req=("${FEDORA_REQ[@]}"); opt=("${FEDORA_OPT[@]}") ;;
        suse)   req=("${SUSE_REQ[@]}");   opt=("${SUSE_OPT[@]}") ;;
        *)      warn "unknown distro: install what the check below lists as missing yourself"; return 0 ;;
    esac
    info "Packages"
    report_hyprland || true

    missing_of "${req[@]}"
    if [ ${#MISSING[@]} -eq 0 ]; then ok "every required package is there: nothing to install"
    else
        warn "required and missing: ${MISSING[*]}"
        ask "Install these?" && want=("${MISSING[@]}")
    fi

    missing_of "${opt[@]}"
    if [ ${#MISSING[@]} -gt 0 ]; then
        warn "optional and missing: ${MISSING[*]}"
        if [ -z "$OPTIONAL" ]; then
            if ask_no "Install the optional ones too?"; then OPTIONAL=1; else OPTIONAL=0; fi
        fi
        [ "$OPTIONAL" = 1 ] && want+=("${MISSING[@]}")
    elif [ -z "$OPTIONAL" ]; then
        if ask_no "Install the optional extras too (fetch logo, shader baker)?"; then OPTIONAL=1; else OPTIONAL=0; fi
    fi

    [ ${#want[@]} -gt 0 ] && install_list "${want[@]}"

    # things some distros have no package for
    case "$FAMILY" in
        fedora) if ! have quickshell && ask "Enable the quickshell COPR (errornointernet/quickshell) and install it?"; then
                    run $SUDO dnf copr enable -y errornointernet/quickshell && run $SUDO dnf install -y quickshell
                fi ;;
    esac
    if [ "$FAMILY" != arch ]; then
        have quickshell || MISSING_MANUAL+=("quickshell -> https://quickshell.org (build from source, needs Qt 6.5+)")
        have awww       || MISSING_MANUAL+=("awww       -> https://codeberg.org/LGFae/awww (cargo build)")
        have matugen    || try_cargo_matugen || MISSING_MANUAL+=("matugen    -> cargo install matugen   (or https://github.com/InioX/matugen/releases)")
    fi
    present hyprland Hyprland || MISSING_MANUAL+=("hyprland   -> https://wiki.hypr.land/Getting-Started/Installation/")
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
        local tools=()
        case "$FAMILY" in arch) tools=(git base-devel) ;; debian|fedora|suse) tools=(git make gcc) ;; esac
        [ ${#tools[@]} -gt 0 ] && ask "Building fetch needs ${tools[*]}. Install?" && install_list "${tools[@]}"
    fi
    if [ "$DRY" = 0 ] && ! { have git && have make && have gcc; }; then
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
# qsb (Qt Shader Baker) turns shaders/gradtext.frag into gradtext.frag.qsb. It lives in Qt's own bin folder, which is often not in PATH:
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

build_shader() {           # build_shader <dir that gets gradtext.frag.qsb>
    local dir="$1" qsb
    info "Screensaver shader (gradtext.frag.qsb)"
    if [ "$DRY" = 0 ] && [ ! -f "$dir/gradtext.frag" ]; then warn "no shader source: the ready-made gradtext.frag.qsb stays in use"; return 0; fi
    if ! qsb="$(find_qsb)"; then
        if [ "$NO_DEPS" = 0 ] && { [ "$OPTIONAL" = 1 ] || { [ -z "$OPTIONAL" ] && ask_no "qsb was not found. Install it (optional, Qt Shader Baker)?"; }; }; then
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
        echo "  \$ qsb --glsl \"100 es,120,150\" --hlsl 50 --msl 12 -o $dir/gradtext.frag.qsb gradtext.frag   "
        return 0
    fi
    if ( cd "$dir" && "$qsb" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o gradtext.frag.qsb gradtext.frag ); then
        ok "gradtext.frag.qsb built"
    else
        err "qsb failed: the ready-made gradtext.frag.qsb stays in use"
    fi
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
    rm -f "$dir/modules/ModKeyboard.qml" "$dir/services/AulaService.qml" "$dir/windows/config/CfgKbColors.qml" "$dir/scripts/aula-rgb" "$dir/README.md" "$dir/CHANGELOG.md" "$dir/install.sh"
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
    if grep -rqE 'ModKeyboard|AulaService|CfgKbColors|aula-rgb|kbEnabled|kbBattery|kbModeList' "$dir"; then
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
    set_setting kbenabled 1 && ok "keyboard RGB switched on"
}

set_setting() {            # set_setting <key> <value>: one line of the shell's settings file
    local cfg="${XDG_CONFIG_HOME:-$HOME/.config}/qs-shell/config"
    if [ "$DRY" = 1 ]; then echo "  \$ set $1=$2 in $cfg"; return 0; fi
    ( umask 077; mkdir -p "$(dirname "$cfg")"; touch "$cfg" )
    if grep -q "^$1=" "$cfg"; then sed -i "s/^$1=.*/$1=$2/" "$cfg"; else echo "$1=$2" >> "$cfg"; fi
    chmod 600 "$cfg"
}

# ------------------------------------------------------------------ laptop (optional)
has_battery() {
    local d
    for d in "${QS_POWER_SUPPLY:-/sys/class/power_supply}"/BAT*; do [ -e "$d" ] && return 0; done
    return 1
}

choose_laptop() {          # LAPTOP stays empty with --yes alone: the setting is not touched then
    [ -n "$LAPTOP" ] && return 0
    [ "$YES" = 1 ] && return 0
    local q="Is this a laptop (battery and power profile support)?" hint="[y/N]" def=n r=""
    case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in tr*) q="Bu bir laptop mu (pil ve güç profili desteği)?" ;; esac
    has_battery && { hint="[Y/n]"; def=y; }
    if read -r -p "$q $hint " r </dev/tty; then r="${r:-$def}"; else r=n; fi
    case "$r" in y|Y|yes|YES|e|E|evet|EVET) LAPTOP=1 ;; *) LAPTOP=0 ;; esac
}

install_laptop() {
    info "Laptop support"
    if [ "$NO_DEPS" = 0 ]; then
        local pkgs=()
        have upower || pkgs+=(upower)
        if ! have powerprofilesctl; then
            if have tlp || have tuned-adm; then warn "TLP / tuned is installed: power-profiles-daemon would conflict with it, so it is not installed (the battery still works)"
            else pkgs+=(power-profiles-daemon); fi
        fi
        if [ ${#pkgs[@]} -gt 0 ] && ask "Install ${pkgs[*]}?"; then
            case "$FAMILY" in
                arch)   run $SUDO pacman -S --needed --noconfirm "${pkgs[@]}" || MISSING_MANUAL+=("${pkgs[*]}") ;;
                debian) install_each $SUDO apt-get install -y -- "${pkgs[@]}" ;;
                fedora) install_each $SUDO dnf install -y -- "${pkgs[@]}" ;;
                suse)   install_each $SUDO zypper --non-interactive install -- "${pkgs[@]}" ;;
                *)      MISSING_MANUAL+=("${pkgs[*]}") ;;
            esac
            case " ${pkgs[*]} " in *" power-profiles-daemon "*)
                have systemctl && { run $SUDO systemctl enable --now power-profiles-daemon || MISSING_MANUAL+=("systemctl enable --now power-profiles-daemon"); } ;;
            esac
        fi
    fi
    set_setting laptop 1 && ok "laptop support switched on (Config > Extras)"
}

# ------------------------------------------------------------------ hyprglass (the island's glass)
# The shell has no compositor blur: the island asks for a background effect only to tell hyprglass where its glass goes
# (mask_mode = "region"), and hyprglass draws its "glass" preset there instead of Hyprland's blur (manage_blur).
HYPR_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/hypr"
# The qshell fork of hyprglass: upstream plus ONLY the region AA patch the island needs (smooth capsule edge, glass shape
# following the island's region). The patch was written with AI; see the fork's README.
HYPRGLASS_REPO="https://github.com/ERDQ/hyprglass"
HYPRGLASS_REPO_NAME="hyprglass-qshell"
HYPRGLASS_UPSTREAM="https://github.com/hyprnux/hyprglass"
HYPRGLASS_MANUAL="hyprglass  -> inside Hyprland: hyprpm update && hyprpm add $HYPRGLASS_REPO && hyprpm enable hyprglass"

hyprpm_repo_of() {         # hyprpm_repo_of <plugin>: name of the hyprpm repository that has it (empty: none)
    have hyprpm || return 0
    hyprpm list 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | awk -v p="$1" '
        /Repository / { r = $0; sub(/.*Repository /, "", r); sub(/ \(by.*$/, "", r); sub(/:$/, "", r) }
        $0 ~ "Plugin " p "$" { print r; exit }'
}

hyprpm_has() {             # hyprpm_has <plugin> [enabled]: the plugin is installed (and enabled)
    have hyprpm || return 1
    local l; l="$(hyprpm list 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | grep -A1 "Plugin $1\$")" || return 1
    [ -z "${2:-}" ] || grep -q "enabled: true" <<<"$l"
}

choose_glass() {           # --yes alone: glass on (it is the shell's look); asked otherwise
    [ -n "$GLASS" ] && return 0
    [ "$YES" = 1 ] && { GLASS=1; return 0; }
    local q="Give the island its glass (builds the hyprglass Hyprland plugin with hyprpm)?" r=""
    case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in tr*) q="Island'a cam efekti verilsin mi (hyprglass Hyprland eklentisi hyprpm ile derlenir)?" ;; esac
    if read -r -p "$q [Y/n] " r </dev/tty; then :; else r=y; fi
    case "$r" in n|N|no|NO|h|H|hayir|hayır|HAYIR) GLASS=0 ;; *) GLASS=1 ;; esac
}

install_hyprglass() {      # install_hyprglass <installed config dir (has hypr/qs-hyprglass.lua)>
    info "hyprglass (the island's glass)"
    local src="$1/hypr/qs-hyprglass.lua" conf="$HYPR_DIR/hyprland.lua" dst="$HYPR_DIR/qs-hyprglass.lua" plugin_ok=0

    # 1) the plugin (qshell fork), built by hyprpm against the running Hyprland
    local repo; repo="$(hyprpm_repo_of hyprglass)"
    if grep -qsE "plugin load.*hyprglass" "$HYPR_DIR"/*.lua 2>/dev/null; then
        # loaded by hand from hyprland.lua (a self-built .so): hyprpm would load a second copy
        warn "your hyprland.lua loads a hyprglass .so itself: left as it is (the island wants the region AA patch from $HYPRGLASS_REPO)"
        plugin_ok=1
    elif [ "$repo" = "$HYPRGLASS_REPO_NAME" ] && hyprpm_has hyprglass enabled; then
        ok "hyprglass (qshell fork) is already installed and enabled"; plugin_ok=1
    elif ! have hyprpm; then
        warn "hyprpm not found (it comes with Hyprland)"; MISSING_MANUAL+=("$HYPRGLASS_MANUAL")
    elif [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
        warn "hyprpm needs a running Hyprland session"; MISSING_MANUAL+=("$HYPRGLASS_MANUAL")
    else
        run hyprpm update || warn "hyprpm update failed (the plugin build may fail too: hyprpm needs git, cmake, meson, cpio and pkg-config)"
        # upstream hyprglass has the same plugin name: it has to go before the fork can be added
        if [ -n "$repo" ] && [ "$repo" != "$HYPRGLASS_REPO_NAME" ]; then
            if ask "hyprglass from \"$repo\" is installed. Replace it with the qshell fork (upstream + the island's region AA patch)?"; then
                run hyprpm remove "$repo" || run hyprpm remove "$HYPRGLASS_UPSTREAM" || warn "hyprpm remove failed"
            else
                warn "kept upstream hyprglass: the island's edge stays stair-stepped (no region AA patch)"
            fi
        fi
        if ! hyprpm_has hyprglass; then
            printf '  %s$%s hyprpm add %s\n' "$B" "$N" "$HYPRGLASS_REPO"
            # hyprpm asks before it builds: the answer was given here already
            if [ "$DRY" = 0 ]; then hyprpm add "$HYPRGLASS_REPO" < <(yes) || warn "hyprpm add failed"; fi
        fi
        if run hyprpm enable hyprglass; then ok "hyprglass enabled"; plugin_ok=1
        else err "hyprglass could not be enabled"; MISSING_MANUAL+=("$HYPRGLASS_MANUAL"); fi
    fi

    # 2) its layer rules, loaded from hyprland.lua (Hyprland 0.55+ Lua config)
    if [ ! -f "$conf" ]; then
        warn "$conf not found (the glass rules are for Hyprland's Lua config, 0.55+)"
        MISSING_MANUAL+=("hyprglass rules -> copy $src next to your hyprland.lua and add: require(\"qs-hyprglass\")")
        return 0
    fi
    run install -Dm644 "$src" "$dst" || { err "could not copy $src"; return 1; }
    if grep -qsE "require *\(? *[\"']qs-hyprglass[\"']" "$conf"; then
        ok "hyprland.lua already loads qs-hyprglass"
    elif grep -sl 'layer *( *"qs-dynamic-island"' "$HYPR_DIR"/*.lua 2>/dev/null | grep -qv "/qs-hyprglass.lua$"; then
        warn "your Hyprland config already has hyprglass rules for qs-dynamic-island: left as they are"
        warn "  the shell expects: hg.layer(\"qs-dynamic-island\", { preset = \"glass\", mask_mode = \"region\" })  (see $dst)"
    elif ask "Load the glass rules from $conf (a backup is made first)?"; then
        run cp -a "$conf" "$conf.bak-qs-hyprglass-$(date +%Y%m%d-%H%M%S)" || return 1
        if [ "$DRY" = 1 ]; then echo "  \$ echo 'require(\"qs-hyprglass\")' >> $conf"
        else printf '\n-- Quickshell: hyprglass glass for the island (installed by install.sh)\nrequire("qs-hyprglass")\n' >> "$conf"; fi
        ok "hyprland.lua loads qs-hyprglass"
    fi

    # 3) hyprpm plugins are not loaded by Hyprland itself: something has to run "hyprpm reload" at start
    if ! grep -qs "hyprpm reload" "$HYPR_DIR"/*.lua 2>/dev/null; then
        warn "nothing runs \"hyprpm reload\" when Hyprland starts: the plugin would not be loaded after a re-login"
        MISSING_MANUAL+=("hyprglass at start -> in hyprland.lua: hl.on(\"hyprland.start\", function() hl.exec_cmd(\"hyprpm reload -n && hyprctl reload\") end)")
    fi

    if [ "$plugin_ok" = 1 ]; then
        [ "$DRY" = 1 ] || { [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && hyprctl reload >/dev/null 2>&1; }
        set_setting blur 1 && ok "glass switched on (Config > Effects > Glass)"
    fi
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
banner() {
    printf '%s' "$C$B"
    cat <<'ART'

                  __         ____
      ____ ______/ /_  ___  / / /
     / __ `/ ___/ __ \/ _ \/ / /
    / /_/ (__  ) / / /  __/ / /
    \__, /____/_/ /_/\___/_/_/
      /_/

ART
    printf '%s' "$N"
}
banner
printf '%sQuickshell config installer%s  (%s, family: %s)\n' "$B" "$N" "${ID:-unknown}" "$FAMILY"
[ "$DRY" = 1 ] && warn "dry run: nothing is changed"

if [ "$CHECK" = 1 ]; then
    info "Checking programs"; check_programs; exit $?
fi

if [ "$NO_DEPS" = 0 ]; then
    if [ -z "$SUDO" ] && [ "$(id -u)" != 0 ] && [ "$DRY" = 0 ]; then
        err "root rights are needed to install packages (sudo or doas not found). Use --no-deps to only copy the config."; exit 1
    fi
    install_packages
    [ "$NO_FETCH" = 0 ] && [ "$OPTIONAL" = 1 ] && install_fetch
fi

INSTALLED=0
if [ "$NO_COPY" = 0 ]; then
    choose_aula
    choose_laptop
    choose_glass
    info "Downloading the config"
    get_source || exit 1
    if [ "$AULA" = 0 ] && [ "$DRY" = 0 ]; then strip_aula "$WORK/config" || exit 1; fi
    if deploy_config; then
        INSTALLED=1
        shell_hook
        build_shader "$TARGET/shaders"
        [ "$AULA" = 1 ] && install_aula "${WORK:+$WORK/config}"
        case "$LAPTOP" in
            1) install_laptop ;;
            0) grep -qs '^laptop=1' "${XDG_CONFIG_HOME:-$HOME/.config}/qs-shell/config" && set_setting laptop 0 ;;
        esac
        [ "$GLASS" = 1 ] && install_hyprglass "$TARGET"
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
  3. Keybinds (optional):    echo MEDIA_TOGGLE > \$XDG_RUNTIME_DIR/qs-shell/fifo        play / pause
                             echo TOGGLE > \$XDG_RUNTIME_DIR/qs-shell/lock_fifo         lock / unlock
TXT
[ "$REQ_OK" = 0 ] || warn "some required programs are missing (see the list above): the shell may not work completely."
exit 0
