import QtQuick
import Quickshell
import Quickshell.Io
import qs.data
import qs.modules

// ---------------------------------------------------------------------
// ServerService - the Server tab: state of the watched machine (the watcher itself is modules/ModServerMonitor) and pacman updates.
// One instance, rootWindow.server.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    property alias updRunProc: updRunProc

    // ---- Server monitor (Server tab + background watcher) ----
    // srvTarget = ssh target of the machine that runs podman: "user@host", an ssh alias, or "local" for this PC.
    // Empty = monitoring off. Key-based ssh is required (BatchMode, no password prompts).
    property string srvTarget: ""

    readonly property string srvHost: { var t = srvTarget.trim(); var i = t.lastIndexOf("@"); return i >= 0 ? t.substring(i + 1) : t; }

    property string srvState: "unknown"      // unknown | up | down

    property string srvPing: ""

    property int srvTemp: -1                 // server CPU temperature in °C (-1 = unknown)

    property int srvLoad: -1                 // server load in % (1 min loadavg / cores)

    readonly property int srvMoodLevel: (srvTemp >= 85 || srvLoad >= 70) ? 2 : ((srvLoad >= 35 || srvTemp >= 75) ? 1 : 0)

    property bool srvPodmanOk: false         // we have a baseline container list

    property string srvError: ""

    property string srvRaw: ""               // raw `podman ps -a` output (or the ssh/podman error text)

    readonly property bool srvShowList: srvState === "up" && srvError === "" && srvContainers.length > 0

    readonly property string srvRawDisplay: srvTarget.trim() === "" ? I18n.tr("Set the ssh target in Config > Connections (or \"local\")")
        : (srvState === "down" ? I18n.tr("Server is offline")
        : (srvError !== "" ? srvRaw : (srvPodmanOk ? I18n.tr("No containers") : I18n.tr("Checking..."))))

    property var srvContainers: []

    property bool srvPrimed: false           // first poll only sets the baseline (no notifications)

    property int srvUpdates: -1              // -1 checking, -2 checkupdates missing, -3 check failed

    readonly property int srvRunning: { var n = 0; for (var i = 0; i < srvContainers.length; i++) if (srvContainers[i].state === "running") n++; return n; }

    // The watcher itself (ssh / podman polling, notifications) is modules/ModServerMonitor.qml: it only exists while Server mode is on.
    Instantiator {
        id: srvModule
        active: mod.host.serverMode
        model: 1
        delegate: ModServerMonitor { host: mod.host }
    }

    function pollServer() { if (srvModule.object) srvModule.object.poll(); }

    function setSrvTarget(t) {
        srvTarget = t.trim();
        srvState = "unknown"; srvPing = ""; srvError = ""; srvRaw = ""; srvContainers = []; srvPodmanOk = false; srvPrimed = false;
        if (srvModule.object) srvModule.object.resetTracking();
        mod.host.saveSettings();
        pollServer();
    }

    // ---- pacman updates ----
    Process {
        id: updCheckProc
        environment: ({ "SRV_TARGET": mod.srvTarget.trim() })
        command: ["bash", Data.script("update-check.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                var v = this.text.trim();
                var n = parseInt(v);
                mod.srvUpdates = (v === "NA") ? -2 : (isNaN(n) ? -3 : n);
                if (mod.updAfterCheck) {
                    mod.updAfterCheck = false;
                    var tt = mod.srvTarget.trim();
                    if (mod.srvUpdates === 0)
                        mod.host.pushNotification("Pacman", "No updates available", ((tt === "" || tt === "local") ? "this machine" : tt) + " is already up to date", false);
                    else
                        mod.startSystemUpdate();   // pending, or the check itself was impossible: just try the update
                }
            }
        }
    }

    function checkUpdates() {
        srvUpdates = -1;
        if (!updCheckProc.running) updCheckProc.running = true;
    }

    property bool updAfterCheck: false   // "Update now" was pressed: check first, run only if something is pending

    // Runs `sudo -n pacman -Syu --noconfirm` in the background ON THE SERVER over ssh (or locally if the target
    // is "local"): no terminal, no password prompt. Needs passwordless sudo for pacman on that machine.
    // When it finishes the script sends notify-send ("System updated" / "Update failed").
    Process {
        id: updRunProc
        environment: ({ "SRV_TARGET": mod.srvTarget.trim() })
        command: ["bash", Data.script("update-run.sh")]
        onRunningChanged: { if (!running) mod.checkUpdates(); }
    }

    function runSystemUpdate() {
        if (updRunProc.running || updCheckProc.running) return;
        updAfterCheck = true;
        checkUpdates();
    }

    function startSystemUpdate() {
        if (updRunProc.running) return;
        var t = srvTarget.trim();
        mod.host.pushNotification("Pacman", "Update started", ((t === "" || t === "local") ? "this machine" : t) + ": pacman -Syu running in the background", false);
        updRunProc.running = true;
    }
}
