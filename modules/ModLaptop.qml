import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.data

// ---------------------------------------------------------------------
// ModLaptop - battery (UPower) and power profile (power-profiles-daemon). Event driven: no timer, no polling.
// Created by services/LaptopService.qml ONLY while laptop support is on.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    readonly property var device: UPower.displayDevice

    property bool present: device !== null && device.ready && device.isLaptopBattery
    property int percent: present ? Math.round(device.percentage * 100) : 0       // Quickshell gives 0 .. 1
    property bool charging: present && !UPower.onBattery

    property int warned: 0          // 0 = nothing yet, 1 = "low" was shown, 2 = "critical" was shown

    onPresentChanged: check()
    onPercentChanged: check()
    onChargingChanged: check()
    Component.onCompleted: check()

    // one notification at 20 % and one at 10 %; armed again after charging (or clearly above the limit)
    function check() {
        if (!present || percent <= 0) return;
        if (charging || percent > 25) { warned = 0; return; }
        var level = percent <= 10 ? 2 : (percent <= 20 ? 1 : 0);
        if (level <= warned) return;
        warned = level;
        host.pushNotification("Battery", level === 2 ? I18n.tr("Battery critical") : I18n.tr("Battery low"), percent + "%", level === 2);
    }

    // true once power-profiles-daemon (or a replacement that speaks powerprofilesctl) answers
    property bool hasProfiles: false

    Process {
        running: true
        command: ["bash", "-c", "command -v powerprofilesctl >/dev/null && powerprofilesctl get 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: mod.hasProfiles = this.text.trim() !== "" }
    }

    readonly property string profileId: PowerProfiles.profile === PowerProfile.PowerSaver ? "saver"
                                        : (PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced")

    function cycleProfile() {
        if (!hasProfiles) return;
        if (profileId === "saver") PowerProfiles.profile = PowerProfile.Balanced;
        else if (profileId === "balanced" && PowerProfiles.hasPerformanceProfile) PowerProfiles.profile = PowerProfile.Performance;
        else PowerProfiles.profile = PowerProfile.PowerSaver;
    }
}
