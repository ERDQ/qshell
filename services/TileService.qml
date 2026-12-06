import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// TileService - the quick settings tiles (Wi-Fi, Bluetooth, night light, do not disturb ...) and the power menu.
// One instance, rootWindow.tiles.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    property alias nightInitTimer: nightInitTimer

    // ---- Quick settings tiles ----
    property bool nightLight: false

    property int nightTemp: 4000

    function tileOn(id) {
        switch (id) {
        case "wifi": return mod.host.hasWifi ? mod.host.wifiOn : mod.host.ethOn;
        case "bt": return mod.host.btOn;
        case "dnd": return mod.host.notifications.dnd;
        case "night": return nightLight;
        case "ada": return mod.host.autoHideIsland;
        case "wpaccent": return mod.host.accentAuto;
        case "gamemode": return mod.host.gameMode.active;
        case "profile": return mod.host.laptop.hasProfiles && mod.host.laptop.profile !== "balanced";
        }
        return false;
    }

    function tileIcon(id) {
        switch (id) {
        case "wifi": return !mod.host.hasWifi ? "󰈀" : (mod.host.wifiOn ? "󰖩" : "󰖪");
        case "bt": return mod.host.btOn ? "󰂯" : "󰂲";
        case "dnd": return mod.host.notifications.dnd ? "󰂛" : "󰂚";
        case "night": return "󰖔";
        case "ada": return mod.host.autoHideIsland ? "󰈉" : "󰈈";
        case "wpaccent": return "󰸉";
        case "gamemode": return "󰊴";
        case "profile": return mod.host.laptop.hasProfiles ? mod.host.laptop.profileIcon() : mod.host.laptop.batteryIcon();
        }
        return "";
    }

    function tileSub(id) {
        switch (id) {
        case "wifi": if (!mod.host.hasWifi) return mod.host.ethOn ? I18n.tr("Connected") : I18n.tr("Not connected"); return !mod.host.wifiOn ? I18n.tr("Off") : (mod.host.wifiSsid !== "" ? mod.host.wifiSsid : I18n.tr("On"));
        case "bt": return !mod.host.btOn ? I18n.tr("Off") : (mod.host.btDevice !== "" ? mod.host.btDevice : I18n.tr("On"));
        case "dnd": return mod.host.notifications.dnd ? I18n.tr("On") : I18n.tr("Off");
        case "night": return nightLight ? nightTemp + "K" : "Off";
        case "ada": return !mod.host.autoHideIsland ? "Fixed" : (mod.host.islandHoverOnly ? "Hidden (hover)" : "Auto-hide");
        case "wpaccent": return mod.host.accentAuto ? "On" : (mod.host.themeName !== "" ? "Theme" : "Off");
        case "gamemode": return mod.host.gameMode.sub();
        case "profile": {
            var bat = mod.host.laptop.hasBattery ? mod.host.laptop.percent + "%" : "";
            if (!mod.host.laptop.hasProfiles) return bat !== "" ? bat : "N/A";
            return mod.host.laptop.profileName();
        }
        }
        return "";
    }

    function tileLabel(m) {
        if (m.id === "profile") return mod.host.laptop.hasBattery ? I18n.tr("Power") + " " + mod.host.laptop.percent + "%" : I18n.tr("Power");
        if (m.id === "wifi") return mod.host.hasWifi ? "Wi-Fi" : "Ethernet";
        return m.label;
    }

    // Pill mode: "fixed" (always there, reserves space), "auto" (auto-hide) or "hidden" (only on hover).
    function setIslandMode(m) {
        if (m === "fixed") { mod.host.autoHideIsland = false; mod.host.islandHoverOnly = false; }
        else if (m === "auto") { mod.host.autoHideIsland = true; mod.host.islandHoverOnly = false; }
        else if (m === "hidden") { mod.host.autoHideIsland = true; mod.host.islandHoverOnly = true; }
        else return;
        mod.host.saveSettings();
    }

    // Fixed -> Auto-hide -> Hidden (only on hover) -> Fixed   (control center tile and the ISLAND_MODE fifo command)
    function cycleIslandMode() {
        if (!mod.host.autoHideIsland) setIslandMode("auto");
        else if (!mod.host.islandHoverOnly) setIslandMode("hidden");
        else setIslandMode("fixed");
    }

    function tileTap(id) {
        switch (id) {
        case "wifi": if (mod.host.hasWifi) toggleWifi(); else tileAlt("wifi"); break;
        case "bt": toggleBluetooth(); break;
        case "dnd": mod.host.notifications.dnd = !mod.host.notifications.dnd; mod.host.saveSettings(); break;
        case "night": toggleNightLight(); break;
        case "ada": cycleIslandMode(); break;
        case "wpaccent": mod.host.setAccentAuto(!mod.host.accentAuto); break;
        case "gamemode": mod.host.gameMode.toggle(); break;
        case "profile": mod.host.laptop.cycleProfile(); break;
        }
    }

    // Right click: settings app for Wi-Fi/BT, change temperature for Night Light
    function tileAlt(id) {
        if (id === "wifi") {
            mod.host.ccVisible = false;
            mod.host.runAction("command -v nm-connection-editor >/dev/null && exec nm-connection-editor", true);
        } else if (id === "bt") {
            mod.host.ccVisible = false;
            mod.host.runAction("command -v blueman-manager >/dev/null && exec blueman-manager", true);
        } else if (id === "night") {
            var temps = [5000, 4500, 4000, 3500, 3000];
            var i = temps.indexOf(nightTemp);
            nightTemp = temps[(i + 1) % temps.length];
            if (nightLight) applyNightLight();
        }
    }

    function toggleWifi() {
        var n = !mod.host.wifiOn;
        mod.host.wifiOn = n;
        mod.host.runAction("nmcli radio wifi " + (n ? "on" : "off"));
        mod.host.statusRefreshTimer.restart();
    }

    function toggleBluetooth() {
        var n = !mod.host.btOn;
        mod.host.btOn = n;
        mod.host.runAction(n ? "rfkill unblock bluetooth 2>/dev/null; bluetoothctl power on" : "bluetoothctl power off");
        mod.host.statusRefreshTimer.restart();
    }

    function applyNightLight() {
        mod.host.runAction("pgrep -x hyprsunset >/dev/null || { setsid hyprsunset >/dev/null 2>&1 & sleep 0.4; }; " +
                  "hyprctl hyprsunset temperature " + (nightLight ? nightTemp : 6500));
    }

    function toggleNightLight() {
        nightLight = !nightLight;
        applyNightLight();
        mod.host.saveSettings();
    }

    Timer { id: nightInitTimer; interval: 900; repeat: false; onTriggered: mod.applyNightLight() }

    // The shell has its own lock screen now (windows/Overlays.qml > LockScreen, state in services/LockService.qml): hyprlock is not used any more.
    function lockScreen() {
        mod.host.screenLock.lockStart();
    }

    function powerActivate(i) {
        mod.host.powerVisible = false;
        if (i === 2) mod.host.logoutProc.running = true;
        else if (i === 3) lockScreen();
        else mod.host.runAction(i === 0 ? "systemctl poweroff" : "systemctl reboot", true);
    }
}
