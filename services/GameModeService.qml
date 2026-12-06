import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.data

// ---------------------------------------------------------------------
// GameModeService - "Game Mode": blur, shadows, animations, hyprglass and hyprslide off while a game is on screen.
// One instance, rootWindow.gameMode.
//
//   auto   : a program started with gamemoderun (gamemoded has registered it) has a window on a VISIBLE workspace.
//            Switch to another workspace and the effects come back; switch back and they go off again.
//            (Workspace instead of fullscreen: windowed / borderless games count too, and alt-tabbing to the desktop
//            gives the normal look back.)
//   manual : the 6th control center tile (or `echo GAMEMODE > fifo`), works without any game.
//
// Hyprland side: scripts/gamemode-fx.sh remembers the current values before turning them off and puts exactly those back,
// so nothing in hyprland.lua is changed. The shell side (island shadow, glass request, its own animations) reads `active`.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    property bool manual: false
    property bool auto: false          // a gamemode game is on a visible workspace
    property bool suppressAuto: false  // the tile was pressed while auto was on: stay off until the game leaves the screen
    property int games: 0              // processes registered with gamemoded

    readonly property bool active: manual || (auto && !suppressAuto)

    function toggle() {
        if (active) { manual = false; if (auto) suppressAuto = true; }
        else { manual = true; }
    }

    function sub() {
        if (manual) return I18n.tr("On");
        if (auto && !suppressAuto) return I18n.tr("Game");
        return games > 0 ? I18n.tr("Off") + " (" + games + ")" : I18n.tr("Off");
    }

    onAutoChanged: if (!auto) suppressAuto = false
    onActiveChanged: applyFx(active ? "off" : "on")

    // ---- Hyprland effects ----
    property var fxQueue: []
    function applyFx(mode) {
        fxQueue = fxQueue.concat([mode]);
        if (!fxProc.running) fxNext();
    }
    function fxNext() {
        if (fxQueue.length === 0) return;
        fxProc.mode = fxQueue[0];
        fxQueue = fxQueue.slice(1);
        fxProc.running = true;
    }
    Process {
        id: fxProc
        property string mode: "on"
        command: ["bash", Quickshell.shellPath("scripts/gamemode-fx.sh"), mode]
        onExited: mod.fxNext()
    }

    // ---- is a game on screen? ----
    function check() { checkDebounce.restart(); }
    Timer {
        id: checkDebounce; interval: 200; repeat: false
        onTriggered: { if (checkProc.running) checkProc.again = true; else checkProc.running = true; }
    }
    Process {
        id: checkProc
        property bool again: false
        command: ["bash", Quickshell.shellPath("scripts/gamemode-check.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                var p = this.text.trim().split(/\s+/);
                if (p.length < 2) return;
                mod.games = parseInt(p[0]) || 0;
                mod.auto = p[1] === "1";
            }
        }
        onRunningChanged: if (!running && again) { again = false; mod.check(); }
    }

    // gamemoded's GameRegistered / GameUnregistered signals (one long-running gdbus, no polling)
    Process {
        id: gmMonitor
        running: true
        command: ["gdbus", "monitor", "--session", "--dest", "com.feralinteractive.GameMode", "--object-path", "/com/feralinteractive/GameMode"]
        stdout: SplitParser { onRead: (line) => { if (line.indexOf("Game") >= 0 || line.indexOf("ClientCount") >= 0) mod.check(); } }
        onRunningChanged: if (!running) gmRestart.restart()
    }
    Timer { id: gmRestart; interval: 5000; repeat: false; onTriggered: { gmMonitor.running = true; mod.check(); } }

    // Window / workspace changes only matter while gamemoded has a game
    readonly property var watchEvents: ({ "openwindow": 1, "closewindow": 1, "movewindow": 1, "movewindowv2": 1, "workspace": 1,
        "workspacev2": 1, "focusedmon": 1, "focusedmonv2": 1, "activespecial": 1, "activespecialv2": 1, "monitorremoved": 1 })
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            var n = event.name;
            if (n === "configreloaded") { if (mod.active) mod.applyFx("resnap"); return; }   // reload brought the effects back
            if (mod.games > 0 && mod.watchEvents[n]) mod.check();
        }
    }

    // A game may already be running when the shell starts; values left behind by a crashed shell are put back (no-op otherwise)
    Component.onCompleted: { applyFx("on"); check(); }
    // shell quits / reloads while active: give the effects back
    Component.onDestruction: { if (active) Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/gamemode-fx.sh"), "on"]); }
}
