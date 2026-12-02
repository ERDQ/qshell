import QtQuick
import Quickshell
import Quickshell.Io
import qs.data
import Quickshell.Hyprland

// ---------------------------------------------------------------------
// WindowService - counts the windows near the island on every monitor (auto-hide: show the pill only on a free desktop).
// One instance, rootWindow.winTrack.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- Windows on every monitor's current workspace (for the auto-hide island: visible only on an empty desktop) ----
    // How close a window may come to the island before the island hides (px below the idle pill / sideways margin)
    readonly property int nearTop: Math.round(40 * mod.host.uiScale) + 14

    readonly property int nearHalfW: Math.round(50 * mod.host.uiScale) + 40

    property var winCounts: ({})

    property bool winCountsKnown: false

    property bool winCountAgain: false

    Process {
        id: winCountProc
        // For every monitor: how many windows on its current workspace reach into the zone around the island
        // (the island's footprint plus a margin). 0 = nothing close, so the auto-hide island stays visible.
        command: ["bash", "-c",
            "m=$(hyprctl -j monitors 2>/dev/null); c=$(hyprctl -j clients 2>/dev/null);" +
            "[ -n \"$m\" ] && [ -n \"$c\" ] || exit 0;" +
            "jq -rn --argjson m \"$m\" --argjson c \"$c\" --argjson top " + mod.nearTop + " --argjson hw " + mod.nearHalfW + " '" +
            "$m[] | . as $mon | (($mon.width / $mon.scale) / 2 + $mon.x) as $cx | [$mon.name, ([$c[] | " +
            "select(.mapped and (.hidden | not) and .workspace.id == $mon.activeWorkspace.id and .monitor == $mon.id) | " +
            "select((.at[1] - $mon.y) < $top and (.at[1] + .size[1] - $mon.y) > 0 and .at[0] < ($cx + $hw) and (.at[0] + .size[0]) > ($cx - $hw))] | length)] | @tsv' 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var map = {};
                var ok = false;
                var lines = this.text.trim().split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var p = lines[i].split("\t");
                    if (p.length >= 2 && p[0] !== "") { map[p[0]] = parseInt(p[1]) || 0; ok = true; }
                }
                if (ok) { mod.winCounts = map; mod.winCountsKnown = true; }
                if (mod.winCountAgain) { mod.winCountAgain = false; winCountDebounce.restart(); }
            }
        }
    }

    Timer {
        id: winCountDebounce
        interval: 60
        repeat: false
        onTriggered: {
            if (!mod.host.autoHideIsland || mod.host.islandHoverOnly) return;   // fixed / hidden mode never look at the counts: no process at all
            mod.winPollNow();
        }
    }

    // ---- In-process window count (no bash / hyprctl / jq: nothing is forked) ----
    // Quickshell keeps a Hyprland IPC connection open anyway. refreshToplevels() / refreshMonitors() ask Hyprland for fresh data over
    // that socket; the answer arrives asynchronously (a few ms), so the counts are computed a moment later from `lastIpcObject`.
    // If this Quickshell build has no such data, winNativeOk turns false and the old bash/hyprctl/jq process (winCountProc) is used.
    property bool winNativeOk: typeof Hyprland.refreshToplevels === "function" && typeof Hyprland.refreshMonitors === "function"

    function winPollProcRun() {
        if (!winCountProc.running) winCountProc.running = true; else winCountAgain = true;
    }

    function winPollNow() {
        if (!winNativeOk) { winPollProcRun(); return; }
        Hyprland.refreshToplevels();
        Hyprland.refreshMonitors();
        winComputeTimer.restart();
    }

    Timer { id: winComputeTimer; interval: 40; repeat: false; onTriggered: mod.winCompute() }

    function winCompute() {
        var mons = Hyprland.monitors ? Hyprland.monitors.values : null;
        var tls = Hyprland.toplevels ? Hyprland.toplevels.values : null;
        if (!mons || !tls || mons.length === 0) return;
        var top = nearTop, hw = nearHalfW;
        var map = {};
        var ok = false;
        var noData = 0;
        for (var i = 0; i < mons.length; i++) {
            var mo = mons[i].lastIpcObject;
            if (!mo || mo.width === undefined) continue;
            var scale = mo.scale || 1;
            var cx = (mo.width / scale) / 2 + mo.x;
            var awid = mo.activeWorkspace ? mo.activeWorkspace.id : -1000000;
            var n = 0;
            for (var j = 0; j < tls.length; j++) {
                var o = tls[j].lastIpcObject;
                if (!o || !o.at || !o.size) { noData++; continue; }
                if (!o.mapped || o.hidden) continue;
                if (!o.workspace || o.workspace.id !== awid || o.monitor !== mo.id) continue;
                if ((o.at[1] - mo.y) < top && (o.at[1] + o.size[1] - mo.y) > 0
                        && o.at[0] < (cx + hw) && (o.at[0] + o.size[0]) > (cx - hw)) n++;
            }
            map[mo.name] = n;
            ok = true;
        }
        // windows exist but none carries geometry: this Quickshell build does not provide it -> old process path
        if (tls.length > 0 && noData >= tls.length * Math.max(1, mons.length)) {
            winNativeOk = false;
            winPollProcRun();
            return;
        }
        if (ok) { winCounts = map; winCountsKnown = true; }
    }

    Timer { running: true; interval: 500; repeat: false; onTriggered: winCountDebounce.restart() }

    Connections { target: mod.host; function onAutoHideIslandChanged() { if (mod.host.autoHideIsland) mod.winPoke(); } }
    Connections { target: mod.host; function onIslandHoverOnlyChanged() { if (!mod.host.islandHoverOnly) mod.winPoke(); } }

    // A Hyprland event that may move windows: look now, and keep looking quickly for a few seconds (a window may still be dragged)
    property bool winPollFast: false

    function winPoke() {
        if (!mod.host.autoHideIsland || mod.host.islandHoverOnly) return;
        winCountDebounce.restart();
        winPollFast = true;
        winPollCalmTimer.restart();
    }

    Timer { id: winPollCalmTimer; interval: 6000; repeat: false; onTriggered: mod.winPollFast = false }

    // Windows can also be dragged / resized without a Hyprland event, so look again every so often (hidden mode only):
    // every 0.6 s right after activity, every 1.5 s when things are quiet.
    Timer { running: mod.host.autoHideIsland && !mod.host.islandHoverOnly; interval: mod.winPollFast ? 600 : 1500; repeat: true; onTriggered: winCountDebounce.restart() }
}
