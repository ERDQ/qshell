import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// ---------------------------------------------------------------------
// StopwatchService - stopwatch
// One instance, rootWindow.stopwatch
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- Stopwatch (kronometre) ----
    property bool running: false

    property real startMs: 0            // Date.now() when the current run started

    property real accumMs: 0            // time collected before the current run

    property real nowMs: 0              // refreshed by the timer while running

    readonly property real elapsedMs: accumMs + (running ? Math.max(0, nowMs - startMs) : 0)

    Timer {
        interval: 40
        repeat: true
        running: mod.running && mod.host.ccVisible && mod.host.ccPage === "sw"
        onTriggered: mod.nowMs = Date.now()
    }

    function toggle() {
        if (running) {
            nowMs = Date.now();
            accumMs = accumMs + (nowMs - startMs);
            running = false;
        } else {
            startMs = Date.now();
            nowMs = startMs;
            running = true;
        }
    }

    function reset() {
        running = false;
        accumMs = 0;
        startMs = 0;
        nowMs = 0;
    }

    function format(ms) {
        var t = Math.floor(ms / 10);                  // centiseconds
        var cs = t % 100;
        var s = Math.floor(t / 100) % 60;
        var m = Math.floor(t / 6000) % 60;
        var h = Math.floor(t / 360000);
        return (h > 0 ? h + ":" : "") + mod.host.pad(m) + ":" + mod.host.pad(s) + "." + mod.host.pad(cs);
    }
}
