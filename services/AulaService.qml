import QtQuick
import Quickshell
import Quickshell.Io
import qs.data
import qs.modules

// ---------------------------------------------------------------------
// AulaService - Aula F75 Max keyboard: switch, colour source, effect; the engine is modules/ModKeyboard.qml.
// One instance, rootWindow.aula. The installer leaves this file out for people without the keyboard.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- Aula F75 Max keyboard (needs ~/.local/bin/aula-rgb and the 2.4G dongle) ----
    // Color source (Configuration > Auto > Keyboard colors): 0 = off (manual color from Keyboard > Colors),
    // 1 = from theme (island background color), 2 = from wallpaper (color extracted from the applied wallpaper).
    // The effect itself is remembered by aula-rgb; the shell only sends the mode / color you pick.
    // MASTER SWITCH (Config > Extras, default OFF): only for people who own an Aula F75 Max and have aula-rgb. While it is off nothing in
    // this section runs: no process, no polling, no Config pages, no battery badge.
    property bool kbEnabled: false

    property int kbColorMode: 2

    property string kbManualHex: "#ffffff"

    property int kbMode: -1                                      // read from aula-rgb's state file at startup

    property int kbBattery: -1                                   // -1 = unknown / keyboard asleep

    readonly property bool kbBatShown: kbEnabled && kbBattery >= 0

    readonly property string kbBin: mod.host.homeDir + "/.local/bin/aula-rgb"

    readonly property string kbCurrentHex: kbColorMode === 1 ? mod.host.bgHex : (kbColorMode === 2 ? mod.host.wpColor : kbManualHex)

    function kbValidHex(h) { return /^#[0-9A-Fa-f]{6}$/.test(h); }

    function kbModeName(id) {
        for (var i = 0; i < mod.host.kbModeList.length; i++) if (mod.host.kbModeList[i].id === id) return mod.host.kbModeList[i].name;
        return "";
    }

    // The engine (send queue, aula-rgb processes, battery polling, color following) is modules/ModKeyboard.qml: it only exists while kbEnabled is on.
    Instantiator {
        id: kbModule
        active: mod.kbEnabled
        model: 1
        delegate: ModKeyboard { host: mod.host }
    }

    function kbSend(args) { if (kbEnabled && kbModule.object) kbModule.object.send(args); }

    function kbBatPoll() { if (kbEnabled && kbModule.object) kbModule.object.batPoll(); }

    // asks the module to push the current color (merges several changes of one tick into one send)
    function kbPoke() { if (kbEnabled && kbModule.object) kbModule.object.poke(); }

    // "--mode N <hex>": the remembered mode is always sent along, so a wiped aula-rgb cache can never reset the effect
    function kbColorArgs() {
        var a = [];
        if (kbModeName(kbMode) !== "") a.push("--mode", String(kbMode));
        if (kbValidHex(kbCurrentHex)) a.push(kbCurrentHex);
        return a;
    }

    function kbPushColor() { if (kbValidHex(kbCurrentHex)) kbSend(kbColorArgs()); }

    // Off: freezes the color that is shown right now as the manual one (same as the shell's own Wallpaper colors)
    function setKbColorMode(m) {
        if (m === 0 && kbColorMode !== 0 && kbValidHex(kbCurrentHex)) kbManualHex = kbCurrentHex;
        kbColorMode = m;
        mod.host.saveSettings();
    }

    // Picking a color by hand turns wallpaper / theme following off
    function setKbManual(hex) {
        kbManualHex = hex;
        kbColorMode = 0;
        mod.host.saveSettings();
        kbSend(kbColorArgs());
    }

    function setKbMode(id) {
        kbMode = id;
        mod.host.saveSettings();               // remembered across reboots (also kept in aula-rgb's own state file)
        kbSend(kbColorArgs());
    }

    onKbEnabledChanged: {
        if (!kbEnabled && (mod.host.cfgSub === "kbmodes" || mod.host.cfgSub === "kbcolors")) mod.host.cfgSub = "extras";     // switched off while on one of its pages
    }
}
