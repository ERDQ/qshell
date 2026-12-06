import QtQuick
import Quickshell
import qs.data
import qs.modules

// ---------------------------------------------------------------------
// LaptopService - optional laptop support (Config > Extras, or install.sh --laptop): battery and power profile.
// modules/ModLaptop.qml is created only while the switch is on. One instance, rootWindow.laptop.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    property bool enabled: false

    Instantiator {
        id: backendModule
        active: mod.enabled
        model: 1
        delegate: ModLaptop { host: mod.host }
    }
    readonly property var backend: backendModule.object

    readonly property bool hasBattery: backend !== null && backend.present
    readonly property int percent: backend !== null ? backend.percent : 0
    readonly property bool charging: backend !== null && backend.charging
    readonly property bool low: hasBattery && !charging && percent <= 20
    readonly property bool hasProfiles: backend !== null && backend.hasProfiles
    readonly property string profile: backend !== null ? backend.profileId : ""

    function batteryIcon() {
        if (charging) return "󰂄";
        var icons = ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
        return icons[Math.max(0, Math.min(10, Math.round(percent / 10)))];
    }

    function profileName() {
        if (profile === "saver") return I18n.tr("Power saver");
        if (profile === "performance") return I18n.tr("Performance");
        return I18n.tr("Balanced");
    }

    function profileIcon() { return profile === "saver" ? "󰌪" : (profile === "performance" ? "󰓅" : "󰾅"); }

    function cycleProfile() { if (backend !== null) backend.cycleProfile(); }
}
