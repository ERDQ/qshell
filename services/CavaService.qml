import QtQuick
import Quickshell
import Quickshell.Io

// ---------------------------------------------------------------------
// CavaService - audio visualizer
// One instance, rootWindow.cava
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- Cava (audio visualizer widget) ----
    // cava only runs while a player reports "Playing"; it writes its own config to $XDG_RUNTIME_DIR/qs-shell/cava.conf.
    property var bars: []

    property string method: "pipewire"          // pipewire | pulse | alsa | ...

    readonly property int count: 48

    readonly property bool wanted: mod.host.mediaStatus === "Playing" || (mod.host.navidrome !== null && mod.host.navidrome.playing)
    // cava (FFT + 30 updates a second of 48 bars) only runs while its widget can actually be seen: not hidden, no fullscreen window, no lock screen
    readonly property bool shouldRun: wanted && !mod.host.widgets.widgetHidden("cava") && !mod.host.fullscreenActive && !mod.host.screenLock.lockActive && !mod.host.screenLock.lockUiUp

    readonly property string script: [
        "d=\"${XDG_RUNTIME_DIR:-$HOME/.cache}/qs-shell\"; mkdir -p -m 700 \"$d\"",
        "cat > \"$d/cava.conf\" <<EOF",
        "[general]",
        "bars = " + count,
        "framerate = 30",
        "[input]",
        "method = " + method,
        "source = auto",
        "[output]",
        "method = raw",
        "raw_target = /dev/stdout",
        "data_format = ascii",
        "ascii_max_range = 100",
        "bar_delimiter = 59",
        "frame_delimiter = 10",
        "[smoothing]",
        "noise_reduction = 70",
        "EOF",
        "exec cava -p \"$d/cava.conf\""
    ].join("\n")

    Process {
        id: proc
        running: mod.shouldRun
        command: ["bash", "-c", mod.script]
        stdout: SplitParser {
            onRead: (line) => {
                var p = line.split(";");
                var arr = [];
                for (var i = 0; i < p.length; i++) {
                    if (p[i] === "") continue;
                    var v = parseInt(p[i]);
                    arr.push(isNaN(v) ? 0 : v);
                }
                if (arr.length === 0) return;
                var old = mod.bars, same = old.length === arr.length;     // silence repeats the same frame: do not touch the 48 bars
                for (var j = 0; same && j < arr.length; j++) if (old[j] !== arr[j]) same = false;
                if (!same) mod.bars = arr;
            }
        }
        onRunningChanged: { if (!running) mod.bars = []; }
    }
}
