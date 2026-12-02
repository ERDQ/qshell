import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// CommandService - the launcher's "> command" and "kill/ name".
// One instance, rootWindow.commands.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- "> command": run a shell command; if it finishes within ~1.5 s its output is shown as a toast ----
    function runLauncherCmd(c) {
        c = (c || "").trim();
        if (c === "") return;
        if (cmdRunProc.running) { mod.host.pushNotification("Command", "Busy", "The previous command is still starting", false); return; }
        cmdRunProc.cmd = c;
        Qt.callLater(function() { cmdRunProc.running = true; });
    }

    Process {
        id: cmdRunProc
        property string cmd: ""
        environment: ({ "QS_CMD": cmd })
        command: cmd === "" ? [] : ["bash", Data.script("run-command.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = this.text.trim();
                if (out !== "") mod.host.pushNotification("Command", "> " + cmdRunProc.cmd, out, false);
            }
        }
    }

    // ---- "kill/ name": killall -9 name, and if that fails pkill -9 name ----
    function killApp(name) {
        var n = (name || "").trim();
        if (n === "") return;
        if (killProc.running) return;
        killProc.target = n;
        Qt.callLater(function() { killProc.running = true; });
    }

    Process {
        id: killProc
        property string target: ""
        environment: ({ "KILL_NAME": target })
        command: target === "" ? [] : ["bash", Data.script("kill-app.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                var r = this.text.trim();
                var n = killProc.target;
                if (r === "killall" || r === "pkill") mod.host.pushNotification("Kill", "Killed " + n, "SIGKILL sent (" + r + " -9)", false);
                else if (r === "none") mod.host.pushNotification("Kill", "Nothing to kill", "No process matches \"" + n + "\"", false);
                else if (r === "short") mod.host.pushNotification("Kill", "Name too short", "Use at least 2 characters", false);
            }
        }
    }
}
