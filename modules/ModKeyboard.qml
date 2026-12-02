import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io

// =========================================================================
//  COMPONENTS OF THIS FILE (inline components, declared below)
// =========================================================================
// ---------------------------------------------------------------------
// ModKeyboard - backend of the Aula F75 Max backlight (needs ~/.local/bin/aula-rgb and the 2.4G dongle).    (was ModKeyboard.qml)
// Created by CoreState.qml > Core02KittyColorSync (Instantiator) ONLY while the keyboard feature is on (Config > Extras, rootWindow.kbEnabled).
// With it off this file is never loaded: no process, no timer, no connection to the shell's colors.
// What stays on `host` (rootWindow), because the Keyboard tab, the Config pages and the settings file use it: kbEnabled, kbColorMode,
// kbManualHex, kbMode, kbBattery, kbCurrentHex, kbColorArgs() and the setKb* functions.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // Everything that talks to the dongle goes through one queue so commands never overlap.
    property var queue: []

    function send(args) {
        queue = [args];             // each command carries mode + color, so the newest unsent one replaces older ones
        pump();
    }

    function pump() {
        if (kbProc.running || kbBatProc.running || queue.length === 0) return;
        var q = queue.slice();
        kbProc.args = q.shift();
        queue = q;
        kbProc.running = true;
    }

    function batPoll() {
        if (!kbProc.running && !kbBatProc.running && queue.length === 0) kbBatProc.running = true;
    }

    function poke() { debounce.restart(); }

    // just switched on: send the color, read the battery (the old onKbEnabledChanged)
    Component.onCompleted: { debounce.restart(); batPoll(); }

    // no delay: the sources (wallpaper color, island background) are plain values, not animated.
    // interval 0 only merges several changes of the same tick into one send.
    Timer {
        id: debounce
        interval: 0
        repeat: false
        onTriggered: {
            if (!mod.host.settingsLoaded || mod.host.kbColorMode === 0) return;   // off = never touch the keyboard on its own
            mod.host.kbPushColor();
        }
    }

    Connections {
        target: mod.host
        function onWpColorChanged() { debounce.restart(); }
        function onBgHexChanged() { debounce.restart(); }
        function onKbColorModeChanged() { debounce.restart(); }
    }

    Process {
        id: kbProc
        property var args: []
        command: [mod.host.kbBin].concat(args)
        onRunningChanged: { if (!running) mod.pump(); }
    }

    Process {
        id: kbBatProc
        command: [mod.host.kbBin, "--battery"]
        stdout: StdioCollector {
            onStreamFinished: {
                var n = parseInt(this.text.trim());
                mod.host.kbBattery = isNaN(n) ? -1 : n;
            }
        }
        onRunningChanged: { if (!running) mod.pump(); }
    }

    // The battery is only shown in the control center and the Config window, so it is only polled while one of them is open
    // (polling also happens once right when it opens, because triggeredOnStart fires when the timer starts running).
    Timer {
        interval: 300000                                         // every 5 minutes while open
        running: mod.host.settingsLoaded && (mod.host.ccVisible || mod.host.configVisible)
        repeat: true
        triggeredOnStart: true
        onTriggered: mod.batPoll()
    }

    // current effect, as last written by aula-rgb (read once)
    Process {
        id: kbStateProc
        running: true
        command: ["bash", "-c", "cat \"${XDG_CACHE_HOME:-$HOME/.cache}/aula-rgb.json\" 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var j = JSON.parse(this.text);
                    if (typeof j.mode === "number") mod.host.kbMode = j.mode;
                } catch (e) {}
            }
        }
    }
}
