import QtQuick
import Quickshell
import Quickshell.Io

// ---------------------------------------------------------------------
// BrightnessService - real backlight through brightnessctl, or software dimming (hyprsunset) when there is none.
// One instance, rootWindow.backlight.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    property string brightnessText: "100"
    property bool hasBacklight: false       // true => brightnessctl, false => hyprsunset
    property bool backlightChecked: false
    property int softBrightness: 100        // value saved in software mode
    property alias updateCcProc: updateCcProc   // re-reads the backlight (run when the control center opens)

    // ---------------- Brightness (brightnessctl + hyprsunset) ----------------
    // We only look at the "backlight" class; otherwise brightnessctl would pick LED devices
    // (ethernet LED etc.) and always show 0%.
    Process {
        id: updateCcProc
        running: true
        command: ["bash", "-c", "brightnessctl -c backlight -m 2>/dev/null | head -n1 | awk -F, '{print $4}' | tr -d '%'"]
        stdout: StdioCollector {
            onStreamFinished: {
                var b = this.text.trim();
                var first = !backlightChecked;
                if (/^\d+$/.test(b)) {
                    hasBacklight = true;
                    brightnessText = b;
                } else {
                    hasBacklight = false;
                }
                backlightChecked = true;
                if (first) mod.initBrightness();
            }
        }
    }

    Process {
        id: brightnessSetProc
        property string cmd: ""
        command: cmd !== "" ? ["bash", "-c", cmd] : []
    }

    // On startup: if there is no backlight, apply the saved software value
    function initBrightness() {
        if (!mod.host.settingsLoaded || !backlightChecked) return;
        if (!hasBacklight) {
            brightnessText = softBrightness.toString();
            if (softBrightness < 100) applyBrightness(softBrightness);
        }
        if (mod.host.tiles.nightLight) mod.host.tiles.nightInitTimer.start();
    }

    function applyBrightness(v) {
        v = Math.round(v);
        // Errors are written to $XDG_RUNTIME_DIR/qs-shell/brightness.log so a failure can be diagnosed
        var log = "\"${XDG_RUNTIME_DIR:-$HOME/.cache}/qs-shell/brightness.log\"";
        if (hasBacklight) {
            brightnessSetProc.cmd = "brightnessctl -c backlight set " + v + "% >" + log + " 2>&1";
        } else {
            // if hyprsunset isn't running, start it first and give it time to open its socket, then set gamma
            brightnessSetProc.cmd =
                "if ! pgrep -x hyprsunset >/dev/null; then setsid hyprsunset >" + log + " 2>&1 </dev/null & sleep 1; fi; " +
                "hyprctl hyprsunset gamma " + v + " >>" + log + " 2>&1";
        }
        Qt.callLater(function() { brightnessSetProc.running = true; });
    }

    function setBrightness(v) {
        var lo = hasBacklight ? 1 : 20;   // in software mode, don't let the screen go fully black
        var next = Math.max(lo, Math.min(100, Math.round(v)));
        brightnessText = next.toString();
        if (!brightnessApplyTimer.running) brightnessApplyTimer.start();
        mod.host.showOsdFor("brightness");
    }

    function changeBrightness(delta) {
        var cur = parseInt(brightnessText);
        if (isNaN(cur)) cur = 100;
        setBrightness(cur + delta);
    }

    // If the wheel spins fast, batch commands and apply the last value
    Timer {
        id: brightnessApplyTimer
        interval: 80
        repeat: false
        onTriggered: {
            if (brightnessSetProc.running) { restart(); return; }
            var v = parseInt(brightnessText) || 100;
            if (!hasBacklight) {
                softBrightness = v;
                mod.host.saveSettings();
            }
            mod.applyBrightness(v);
        }
    }
}
