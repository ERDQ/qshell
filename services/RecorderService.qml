import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// RecorderService - screen recorder state (control center button, TOGGLE_REC)
// One instance, rootWindow.recorder
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- Screen recorder (gpu-screen-recorder, same command as the `kayit` alias) ----
    // Button in the control center (General tab), or:  echo TOGGLE_REC > /tmp/qs_fifo
    // Start = detached script (survives a Quickshell reload); Stop = SIGINT so the mp4 is finalized.
    // When the recorder exits the script copies the file to the clipboard as a uri-list and notifies.
    property string args: "-w screen -f 180 -a default_output"

    property string dir: Quickshell.env("HOME") + "/Videos"

    property bool active: false

    property bool stopping: false

    property int elapsed: 0

    property int watch: 0              // keeps polling for a few seconds after start / stop

    Process {
        id: toggleProc
        environment: ({ "REC_DIR": mod.dir, "REC_ARGS": mod.args, "REC_SCRIPT": Data.recScript })
        command: ["bash", "-c", Data.recToggleScript]
    }

    // prints the seconds the recorder has been running, or -1
    Process {
        id: pollProc
        command: ["bash", "-c", "p=$(pgrep -x gpu-screen-reco | head -n1); if [ -n \"$p\" ]; then ps -o etimes= -p \"$p\" | tr -d ' '; else echo -1; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                var v = parseInt(this.text.trim());
                if (isNaN(v)) v = -1;
                mod.active = v >= 0;
                mod.elapsed = v >= 0 ? v : 0;
                if (v < 0) mod.stopping = false;
            }
        }
    }

    Timer {
        interval: (mod.host.ccVisible || mod.watch > 0) ? 1000 : 3000
        repeat: true
        running: mod.host.ccVisible || mod.active || mod.watch > 0
        triggeredOnStart: true
        onTriggered: {
            if (mod.watch > 0) mod.watch--;
            if (!pollProc.running) pollProc.running = true;
        }
    }

    // one check shortly after startup: picks up a recording that is already running
    Timer { running: true; interval: 800; repeat: false; onTriggered: pollProc.running = true }

    function toggle() {
        if (toggleProc.running) return;
        if (active) stopping = true;
        else mod.host.ccVisible = false;               // so the panel itself is not in the video
        watch = 8;
        toggleProc.running = true;
    }

    function label() {
        if (stopping) return "Saving…";
        if (!active) return "Record";
        var s = elapsed;
        if (s >= 3600) return Math.floor(s / 3600) + ":" + mod.host.pad(Math.floor(s % 3600 / 60)) + ":" + mod.host.pad(s % 60);
        return mod.host.pad(Math.floor(s / 60)) + ":" + mod.host.pad(s % 60);
    }
}
