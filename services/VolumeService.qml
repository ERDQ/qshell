import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// VolumeService - the default sink: value, mute, changes from the slider / keys.
// One instance, rootWindow.volume.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    property alias volumeApplyTimer: volumeApplyTimer
    property alias volumeDebounce: volumeDebounce
    property alias volumeSetProc: volumeSetProc

    // pactl events can arrive back to back: collapse into a single read
    Timer {
        id: volumeDebounce
        interval: 40
        repeat: false
        onTriggered: {
            if (mod.host.volumeProc.running) { restart(); return; }
            mod.host.volumeProc.running = true;
        }
    }

    property int volumeValue: 50

    property bool volumeMuted: false

    property bool sliderDragging: false

    Process {
        id: volumeSetProc
        property string cmd: ""
        command: cmd !== "" ? ["bash", "-c", cmd] : []
    }

    Timer {
        id: volumeApplyTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (volumeSetProc.running) { restart(); return; }
            volumeSetProc.cmd = "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume @DEFAULT_AUDIO_SINK@ " + mod.volumeValue + "%";
            Qt.callLater(function() { volumeSetProc.running = true; });
        }
    }

    function setVolume(v) {
        volumeValue = Math.max(0, Math.min(100, Math.round(v)));
        volumeMuted = false;
        mod.host.currentVolumeText = "%" + volumeValue;
        if (!volumeApplyTimer.running) volumeApplyTimer.start();
        mod.host.showOsdFor("volume");
    }

    function changeVolume(delta) { setVolume(volumeValue + delta); }

    function toggleMute() {
        volumeMuted = !volumeMuted;
        mod.host.runAction("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle");
        mod.host.showOsdFor("volume");
    }

    function volumeIcon() {
        if (volumeMuted || volumeValue <= 0) return "󰖁";
        if (volumeValue < 34) return "󰕿";
        if (volumeValue < 67) return "󰖀";
        return "󰕾";
    }
}
