import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// DepsService - tells the user when a program the shell calls is not installed (without it the feature just does nothing).
// One instance, rootWindow.deps. A notification is sent only when the list changes; Config > General always shows it.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    property var missing: []        // command names that were not found
    property bool checked: false    // at least one check has finished

    // command -> what stops working without it (translation keys)
    readonly property var features: ({
        "playerctl": "media keys and track info",
        "wpctl": "volume",
        "pactl": "volume events",
        "brightnessctl": "screen brightness",
        "notify-send": "notifications from scripts",
        "wl-copy": "clipboard",
        "python3": "web search",
        "curl": "weather and downloads",
        "matugen": "colors from the wallpaper",
        "awww": "wallpapers",
        "nmcli": "Wi-Fi",
        "bluetoothctl": "Bluetooth",
        "mpv": "Navidrome player"
    })

    // only what the switched-on features need
    function wanted() {
        var w = ["playerctl", "wpctl", "pactl", "brightnessctl", "notify-send", "wl-copy", "python3", "curl", "matugen", "awww"];
        if (mod.host.showWifiTab) w.push("nmcli");
        if (mod.host.showBtTab) w.push("bluetoothctl");
        if (mod.host.serverMode) w.push("mpv");
        return w;
    }

    function describe(cmd) { return cmd + " (" + I18n.tr(features[cmd] || cmd) + ")"; }
    readonly property string summary: missing.map(function(c) { return mod.describe(c); }).join(", ")

    function check() {
        if (proc.running) return;
        proc.command = ["bash", "-c",
            "f=\"${XDG_CACHE_HOME:-$HOME/.cache}/qs-shell/missing\"; m=''; " +
            "for c in \"$@\"; do command -v \"$c\" >/dev/null 2>&1 || m=\"$m $c\"; done; m=\"${m# }\"; " +
            "old=\"$(cat \"$f\" 2>/dev/null)\"; mkdir -p \"${f%/*}\" && printf '%s\\n' \"$m\" > \"$f\"; " +
            "echo \"MISSING $m\"; [ \"$m\" != \"$old\" ] && echo NEW; true",
            "qs-deps"].concat(wanted());
        proc.running = true;
    }

    function apply(text) {
        var lines = String(text).split("\n");
        if (lines[0].indexOf("MISSING") !== 0) return;
        var list = lines[0].substring(7).trim();
        missing = list === "" ? [] : list.split(/\s+/);
        checked = true;
        if (missing.length > 0 && lines[1] === "NEW")
            mod.host.pushNotification("Shell", I18n.tr("Missing programs"), summary, false);
    }

    Process {
        id: proc
        stdout: StdioCollector { onStreamFinished: mod.apply(this.text) }
    }

    // a little after start: the settings are loaded and the notification list is ready by then
    Timer { interval: 8000; running: true; onTriggered: mod.check() }
}
