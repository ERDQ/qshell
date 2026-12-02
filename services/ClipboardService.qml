import QtQuick
import Quickshell
import Quickshell.Io
import qs.data
import Quickshell.Hyprland

// ---------------------------------------------------------------------
// ClipboardService - text clipboard history (memory only), its FIFO and the picker's state.
// One instance, rootWindow.clipboard.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- Clipboard history ----
    // `wl-paste --watch` collects every text copy (RAM only, newest first, last clipMax items).
    // Own FIFO, separate from $XDG_RUNTIME_DIR/qs-shell/fifo:
    //     echo TOGGLE_CLIP > $XDG_RUNTIME_DIR/qs-shell/clip_fifo      open / close the picker
    //     echo CLEAR_CLIP  > $XDG_RUNTIME_DIR/qs-shell/clip_fifo      wipe the history
    property var clipHistory: []

    property bool clipVisible: false

    property string clipScreen: ""            // monitor the picker was opened on

    readonly property int clipMax: 60

    readonly property int clipMaxChars: 30000

    function clipAdd(text) {
        if (text === undefined || text === null) return;
        if (String(text).trim() === "") return;
        if (text.length > clipMaxChars) text = text.substring(0, clipMaxChars);
        var arr = clipHistory.filter(function(t) { return t !== text; });
        arr.unshift(text);
        if (arr.length > clipMax) arr.length = clipMax;
        clipHistory = arr;
    }

    function clipRemove(text) {
        clipHistory = clipHistory.filter(function(t) { return t !== text; });
    }

    function clipSelect(text) {
        clipVisible = false;
        clipAdd(text);                         // bubbles to the top right away
        clipCopyProc.text = text;
        Qt.callLater(function() { clipCopyProc.running = true; });
    }

    function toggleClip() {
        clipVisible = !clipVisible;
        if (clipVisible) {
            var m = Hyprland.focusedMonitor;
            clipScreen = (m && m.name) ? m.name : "";
            mod.host.ccVisible = false;
            mod.host.powerVisible = false;
            mod.host.launcherVisible = false;
        }
    }

    Process {
        id: clipWatchProc
        running: true
        // python turns every clipboard event into ONE json line, so multi-line / unicode text is safe
        command: ["wl-paste", "--type", "text", "--watch", "python3", "-c",
                  "import sys,json; sys.stdout.write(json.dumps(sys.stdin.buffer.read().decode('utf-8','replace'))+chr(10)); sys.stdout.flush()"]
        stdout: SplitParser {
            onRead: (line) => {
                try { mod.clipAdd(JSON.parse(line)); } catch (e) {}
            }
        }
    }

    Process {
        id: clipCopyProc
        property string text: ""
        environment: ({ "QS_CLIP": text })
        command: text === "" ? [] : ["bash", "-c", "printf '%s' \"$QS_CLIP\" | wl-copy >/dev/null 2>&1"]
    }

    Process {
        id: clipFifoProc
        running: true
        command: ["bash", Quickshell.shellPath("scripts/qs-fifo.sh"), "clip_fifo", "/tmp/qs_clip_fifo"]
        stdout: SplitParser {
            onRead: (line) => {
                var cmd = line.trim();
                if (mod.host.screenLock.lockBlocksInput) return;          // lock screen up: the clipboard FIFO is ignored too
                if (cmd === "TOGGLE_CLIP") { if (!mod.host.fullscreenActive) mod.toggleClip(); }
                else if (cmd === "CLEAR_CLIP") mod.clipHistory = [];
            }
        }
    }

    property int clipLauncherCount: 8        // 1 .. 30 (never more than clipMax)

    function clearClipHistory() { clipHistory = []; }
}
