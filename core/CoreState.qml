import QtQuick
import QtQml
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data
import qs.modules
import qs.services

// =========================================================================
//  CoreState.qml - shell state & logic, part 1 of 2 (the base of Core.qml)
//
//  The shell's state, settings and backends are ONE object (`rootWindow`) that used to be split over a chain of 18 files, each extending
//  the one before it. The chain is now two files: this one (constants, theme, settings file, live status, control center backends,
//  launcher) and Core.qml (animations, widget positions, wallpaper backend, helpers, hot-plug, options, lock / clipboard).
//  Everything stays a member of `rootWindow`, so rootWindow.<name> works from every window as before.
//
//  Parts in this file (each one used to be a file of its own):
//   CoreConstants
//   Core01ThemeTokens
//   Core02KittyColorSync
//   Core03SettingsFile
//   Core04LiveStatus
//   Core05LiveStatusMore
//   Core06ControlCenterBackends
//   Core07Launcher
//
//  Optional engines (Modules.qml) are created from here with an Instantiator, only while their switch is on.
// =========================================================================
Scope {

    // #####################################################################
    // #  PART 00 / CoreConstants
    // #####################################################################
    id: rootWindow

    // ---- constants that live in Data.qml > Scripts / Data.qml > Presets / Data.qml > Strings (kept as root properties, so rootWindow.<name> / host.<name> still work) ----
    readonly property var _dayNames: Data._dayNames
    readonly property string kittyScript: Data.kittyScript
    readonly property var kbColorModes: Data.kbColorModes   // aula
    readonly property var kbModeList: Data.kbModeList   // aula
    readonly property var kbPalette: Data.kbPalette   // aula
    readonly property var accentBase: Data.accentBase
    readonly property var themePresets: Data.themePresets
    readonly property var colorModes: Data.colorModes
    readonly property var bgBase: Data.bgBase
    readonly property var _dayNamesEn: Data._dayNamesEn
    readonly property var _monthNamesEn: Data._monthNamesEn
    readonly property var _monthNamesUp: Data._monthNamesUp
    readonly property var ccTileModel: Data.ccTileModel
    readonly property var powerModel: Data.powerModel
    readonly property var ccTopTabs: Data.ccTopTabs
    readonly property var cfgSubTabs: Data.cfgSubTabs
    readonly property var ndSubTabs: Data.ndSubTabs
    readonly property var animSliderModel: Data.animSliderModel
    readonly property var lockLookModel: Data.lockLookModel
    readonly property var fetchSizeModel: Data.fetchSizeModel
    readonly property var fetchWidgetSizeModel: Data.fetchWidgetSizeModel
    readonly property var lockFetchSizeModel: Data.lockFetchSizeModel
    readonly property var fontModel: Data.fontModel
    readonly property var fxBlurModel: Data.fxBlurModel
    readonly property var islandPillModel: Data.islandPillModel
    readonly property var trackAnimModel: Data.trackAnimModel
    readonly property var lockMinModel: Data.lockMinModel
    readonly property var lockAnimModel: Data.lockAnimModel
    readonly property var wpAnimModel: Data.wpAnimModel
    readonly property var clipCountModel: Data.clipCountModel
    readonly property var matugenSchemes: Data.matugenSchemes
    readonly property var fxBgModel: Data.fxBgModel
    readonly property var fxShadowModel: Data.fxShadowModel
    readonly property string cmdRunScript: Data.cmdRunScript
    readonly property string killScript: Data.killScript
    readonly property var widgetDefaults: Data.widgetDefaults
    readonly property string srvScript: Data.srvScript
    readonly property string updCheckScript: Data.updCheckScript
    readonly property string updRunScript: Data.updRunScript
    readonly property var moodFaces: Data.moodFaces
    readonly property var moodLabels: Data.moodLabels
    readonly property var moodColors: Data.moodColors

    // #####################################################################
    // #  PART 01 / Core01ThemeTokens
    // #    [01] THEME TOKENS
    // #    [02] WALLPAPER & PICKER STATE
    // #    [03] LAUNCHER CALCULATOR
    // #    [04] SHELL TRIGGERS & FULLSCREEN GUARD
    // #    [05] SHARED UI STATE
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias scanWallpaperDirsProc: scanWallpaperDirsProc
    property alias fullscreenDebounce: fullscreenDebounce
    property alias fullscreenProc: fullscreenProc
    property alias refocusProc: refocusProc

    // =====================================================================
    //  [01] THEME TOKENS
    //       Background, text and accent colors, corner radii and font sizes that every part of the UI reads.
    //       Changed from Configuration > Colors / Themes / Auto (see sections 9 and 10).
    // =====================================================================
    // Island background color. Change bgHex to modify it (control panel > Colors)
    property string bgHex: "#000000"

    property color themeBg: bgHex

    readonly property real bgLum: themeBg.r * 0.299 + themeBg.g * 0.587 + themeBg.b * 0.114

    // If the background is light, the text color darkens (avoids unreadable text on light colors)
    property color themeFg: bgLum > 0.55 ? "#1E1E2E" : "#CDD6F4"

    Behavior on themeFg { ColorAnimation { duration: 250 } }

    property color themeAltBg: Qt.rgba(themeAccent.r, themeAccent.g, themeAccent.b, 0.08)

    property color themeSurfaceHi: Qt.rgba(themeAccent.r, themeAccent.g, themeAccent.b, 0.16)

    property color themeOnAccent: (themeAccent.r * 0.299 + themeAccent.g * 0.587 + themeAccent.b * 0.114) > 0.55 ? "#11111B" : "#FFFFFF"

    readonly property int radiusL: 20

    readonly property int radiusM: 12

    // Font size (percent) and letter spacing (tenths of a pixel), set in Config > Font
    property int fontSizePct: 100

    property int fontSpacing10: 0

    readonly property real fontSpacing: fontSpacing10 / 10

    readonly property int fsTitle: Math.round(15 * fontSizePct / 100)

    readonly property int fsBody: Math.round(13 * fontSizePct / 100)

    readonly property int fsSmall: Math.round(11 * fontSizePct / 100)

    property color themeAccentFg: "#11111B"

    property color themeAccent: "#FFFFFF"

    // Accent color source: true = automatic from wallpaper, false = manually chosen / theme
    property bool accentAuto: true

    property string accentHex: "#ffffff"

    property string themeName: ""

    Behavior on themeAccent { ColorAnimation { duration: 600; easing.type: Easing.InOutQuad } }

    Behavior on themeBg { ColorAnimation { duration: 250; easing.type: Easing.InOutQuad } }

    onThemeAccentChanged: {
        borderDebounce.restart();
        kittyDebounce.restart();
    }

    property color themeBorder: Qt.rgba(themeAccent.r, themeAccent.g, themeAccent.b, 0.3)

    property color themeMuted: Qt.rgba(themeAccent.r, themeAccent.g, themeAccent.b, 0.5)

    // =====================================================================
    //  [02] WALLPAPER & PICKER STATE
    //       Picker visibility and filters, wallpaper folders, the image currently shown on the desktop.
    // =====================================================================
    property string dayText: "..."

    property bool wallpaperPickerVisible: false

    // "" = normal picker; "Workshop" = only the Steam workshop wallpapers (opened with "w/live" in the launcher)
    property string wpSourceFilter: ""

    // true: workshop wallpapers appear in the picker ONLY through "w/live" (set to false to mix them into the normal picker again)
    property bool workshopOnlyViaLive: true

    readonly property var wpShown: {
        var all = wallpaperFolders;
        if (wpSourceFilter !== "")
            return all.filter(function(x) { return x.source === wpSourceFilter; });
        if (workshopOnlyViaLive)
            return all.filter(function(x) { return x.source !== "Workshop"; });
        return all;
    }

    onWallpaperPickerVisibleChanged: { if (!wallpaperPickerVisible) wpSourceFilter = ""; }

    // Folder scanned by the wallpaper picker (chosen with w/ in the launcher; the Steam workshop is separate: w/live)
    // Home directory of whoever runs the shell (used instead of any hardcoded /home/<user>)
    readonly property string homeDir: Quickshell.env("HOME")

    // All settings made in the Config window live in ONE file: ~/.config/qs-shell/config  (key=value lines, mode 600).
    // Older versions kept it in ~/.cache/qs_settings: that file is moved here on the first start (see CoreState.qml > Core03SettingsFile).
    readonly property string settingsDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/qs-shell"
    readonly property string settingsPath: settingsDir + "/config"

    property string wallpaperDir: Quickshell.env("HOME") + "/wallpapers/genel/"

    // Array holding the existing folders under ~/wallpapers
    property var wallpaperSubfolders: []

    // Process that lists the folder names under ~/Wallpapers.
    // The list is rebuilt from scratch on every run (stays current when folders are added/removed).
    Process {
        id: scanWallpaperDirsProc
        command: ["sh", "-c", "ls -1d \"$HOME\"/wallpapers/*/ 2>/dev/null | xargs -r -n1 basename"]
        stdout: StdioCollector {
            onStreamFinished: {
                var arr = this.text.split("\n").map(function(x) { return x.trim(); }).filter(function(x) { return x !== ""; });
                rootWindow.wallpaperSubfolders = arr;
            }
        }
    }

    function rescanWallpaperDirs() {
        if (!scanWallpaperDirsProc.running) scanWallpaperDirsProc.running = true;
    }

    // Scan folders on startup
    Component.onCompleted: {
        fullscreenDebounce.restart();
        scanWallpaperDirsProc.running = true;
    }

    // Corner radius of picker cards (0 = fully sharp). Control center > Picker
    property int wpRadius: 16

    // Image currently shown on the desktop (drawn by Quickshell) and the previous one for transitions
    property string wallpaperImage: ""

    property string wallpaperPrev: ""

    function fileUrl(p) {
        return "file://" + String(p).split("/").map(encodeURIComponent).join("/");
    }

    property var wallpaperFolders: []

    property string currentWallpaper: ""

    property bool islandExpandedByShortcut: false

    // =====================================================================
    //  [03] LAUNCHER CALCULATOR
    //       safeEval(): small expression parser behind the math results typed into the launcher.
    // =====================================================================
    function safeEval(expr) {
        var s = expr.trim();
        if (!/^[\d+\-*\/().\s]+$/.test(s)) return "...";
        var tokens = s.match(/(\d+\.?\d*|[+\-*\/()])/g);
        if (!tokens) return "...";
        try {
            var stack = [], ops = [], prec = {"+":1,"-":1,"*":2,"/":2};
            function applyOp() {
                var b = stack.pop(), a = stack.pop(), op = ops.pop();
                if (op==="+") stack.push(a+b);
                else if (op==="-") stack.push(a-b);
                else if (op==="*") stack.push(a*b);
                else if (op==="/") stack.push(b!==0 ? a/b : NaN);
            }
            for (var i=0;i<tokens.length;i++) {
                var t = tokens[i];
                if (/^[\d.]/.test(t)) {
                    stack.push(parseFloat(t));
                } else if (t==="(") {
                    ops.push(t);
                } else if (t===")") {
                    while (ops.length && ops[ops.length-1]!=="(") applyOp();
                    ops.pop();
                } else {
                    while (ops.length && ops[ops.length-1]!=="(" && prec[ops[ops.length-1]]>=prec[t]) applyOp();
                    ops.push(t);
                }
            }
            while (ops.length) applyOp();
            var r = stack[0];
            if (r === undefined || isNaN(r) || !isFinite(r)) return "...";
            return (Math.round(r*1e10)/1e10).toString();
        } catch(e) { return "..."; }
    }

    // =====================================================================
    //  [04] SHELL TRIGGERS & FULLSCREEN GUARD
    //       Island toggle trigger file, focus helper and the fullscreen guard
    //       (panel shortcuts are ignored while a window is fullscreen).
    // =====================================================================
    Process {
        id: refocusProc
        command: ["bash", "-c",
            "addr=$(hyprctl activewindow -j 2>/dev/null | jq -r '.address // empty' 2>/dev/null);" +
            "[ -n \"$addr\" ] || exit 0;" +
            "if [ \"$QS_LUA\" = 1 ]; then hyprctl dispatch \"hl.dsp.focus({ window = 'address:$addr' })\";" +
            "else hyprctl dispatch focuswindow \"address:$addr\"; fi"
        ]
        environment: ({ "QS_LUA": Hyprland.usingLua ? "1" : "0" })
    }

    // ---- Fullscreen guard ----
    // While a window is fullscreen on the focused workspace, panel shortcuts (launcher, control center, power,
    // wallpaper picker, clipboard, island expand) are ignored so they can't steal keyboard focus.
    // Toast and volume / brightness OSD still show (overlay layer) and never take keyboard focus.
    property bool fullscreenActive: false

    onFullscreenActiveChanged: {
        if (fullscreenActive) {
            launcherVisible = false; ccVisible = false; powerVisible = false;
            clipVisible = false; wallpaperPickerVisible = false; islandExpandedByShortcut = false;
        }
    }

    Process {
        id: fullscreenProc
        command: ["hyprctl", "activeworkspace", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                var fs = false;
                try { fs = JSON.parse(this.text).hasfullscreen === true; } catch (e) {}
                rootWindow.fullscreenActive = fs;
            }
        }
    }

    Timer { id: fullscreenDebounce; interval: 80; repeat: false; onTriggered: { if (!fullscreenProc.running) fullscreenProc.running = true; } }

    // ---- ONE Hyprland event handler for the whole shell (it used to be three separate Connections, each comparing the
    //      event name against a long || chain). The sets below are plain lookup tables. ----
    readonly property var hyprFullscreenEvents: ({
        "fullscreen": 1, "workspace": 1, "workspacev2": 1, "focusedmon": 1, "focusedmonv2": 1,
        "activewindow": 1, "activewindowv2": 1, "openwindow": 1, "closewindow": 1, "movewindow": 1 })

    readonly property var hyprWindowEvents: ({
        "openwindow": 1, "closewindow": 1, "movewindow": 1, "movewindowv2": 1, "workspace": 1, "workspacev2": 1,
        "focusedmon": 1, "focusedmonv2": 1, "createworkspace": 1, "createworkspacev2": 1, "destroyworkspace": 1,
        "destroyworkspacev2": 1, "moveworkspace": 1, "moveworkspacev2": 1, "monitoradded": 1, "monitorremoved": 1,
        "monitoraddedv2": 1, "monitorremovedv2": 1, "fullscreen": 1, "changefloatingmode": 1 })

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            var n = event.name;
            if (rootWindow.hyprFullscreenEvents[n]) fullscreenDebounce.restart();
            if (rootWindow.hyprWindowEvents[n]) rootWindow.winPoke();
            if (n === "configreloaded") hyprReloadTimer.restart();
        }
    }

    // =====================================================================
    //  [05] SHARED UI STATE
    //       Which panels are open, launcher data, brightness / appearance flags and the settingsLoaded gate.
    // =====================================================================
    property bool launcherVisible: false

    property string launcherMode: "app"
    property string launcherPrefill: ""       // text the launcher puts in its field when it opens (TOGGLE_NAVI_SEARCH: "m/")

    property var launcherItems: []

    property var appList: []

    property var appUsageCount: ({})

    property string mathResult: ""

    property string currentTimeText: "00:00"

    property string currentTrackText: I18n.tr("No track playing")

    property string currentVolumeText: "%50"

    property bool ccVisible: false

    property bool powerVisible: false

    // Brightness: real brightness if a backlight (brightnessctl) exists,
    // otherwise (TV / monitor without DDC/CI) software dimming via hyprsunset gamma.
    property string brightnessText: "100"

    property bool hasBacklight: false       // true => brightnessctl, false => hyprsunset

    property bool backlightChecked: false

    property bool settingsLoaded: false

    property int softBrightness: 100        // value saved in software mode

    // true  = island hidden normally, appears on mouse hover (hover panel does not open)
    // false = old mode: island always visible, expands on hover
    property bool autoHideIsland: true
    // third mode (needs autoHideIsland): the island NEVER comes by itself, not even when the desktop is empty: only when the mouse goes
    // to the top (and for toasts, the volume indicator, menus ...). Tile "Island" in the control center cycles Fixed -> Auto-hide -> Hidden.
    property bool islandHoverOnly: false

    property bool shadowEnabled: true      // soft shadow around the island

    property bool bgAuto: false            // island background follows the wallpaper color

    property int bgLight: 10               // lightness (%) of the wallpaper-derived background

    property int bgTint: 45                // how strongly the wallpaper hue tints the background (%)

    property string wpColor: ""            // last color extracted from the wallpaper

    property int glassOpacity: 72          // island background opacity (%) while blur is on; lower = more glass

    property int shadowLevel: 60           // shadow intensity 0..100

    property int shadowSize: 24            // shadow spread in px

    property real uiScale: 1.0             // island scale; change via 'uiscale=1.15' in ~/.config/qs-shell/config

    property bool blurEnabled: false      // glass blur behind the island (needs Quickshell >= 0.3.0 + compositor support)

    property bool anyMenuVisible: ccVisible || powerVisible || launcherVisible || clipVisible

    onAnyMenuVisibleChanged: {
        if (!anyMenuVisible && typeof refocusProc !== "undefined") refocusProc.running = true;
    }
 

    // #####################################################################
    // #  PART 02 / Core02KittyColorSync
    // #    [06] KITTY COLOR SYNC
    // #    [07] KEYBOARD - Aula F75 Max backlight   // aula
    // #    [10] WALLPAPER COLORS & THEME SELECTION
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias borderDebounce: borderDebounce
    property alias kittyDebounce: kittyDebounce
    property alias kittyThemeProc: kittyThemeProc
    property alias borderProc: borderProc
    property alias borderRestoreProc: borderRestoreProc

    // =====================================================================
    //  [06] KITTY COLOR SYNC
    //       Recolors kitty terminals from the accent color. The accent is darkened (kittyDimPct) and its brightness
    //       is capped (kittyMaxLum) so the terminal never looks lighter than the dark island / wallpaper around it.
    //       Triggered (debounced) by onThemeAccentChanged at the top.
    // =====================================================================
    // How much of the accent's brightness the kitty background keeps (100 = the accent itself, lower = darker)
    property int kittyDimPct: 60

    // Highest brightness (0-255, perceived luma) the kitty background may have; very bright accents (white, yellow) are pulled down to it
    property int kittyMaxLum: 110

    property string kittyLastKey: ""

    // themeAccent animates for 600 ms (it changes every frame): wait until it has settled, then send once
    Timer { id: kittyDebounce; interval: 350; repeat: false; onTriggered: rootWindow.syncKittyColors() }

    function syncKittyColors() {
        var hex = themeAccent.toString();
        var key = hex + "|" + kittyDimPct + "|" + kittyMaxLum;
        if (key === kittyLastKey) return;                 // nothing new to send
        if (kittyThemeProc.running) { kittyThemeProc.again = true; return; }
        kittyLastKey = key;
        kittyThemeProc.hexColor = hex;
        kittyThemeProc.running = true;
    }

    onKittyDimPctChanged: kittyDebounce.restart()

    onKittyMaxLumChanged: kittyDebounce.restart()

    Process {
        id: kittyThemeProc
        property string hexColor: ""
        property bool again: false
        command: ["bash", "-c", rootWindow.kittyScript]
        environment: ({"HEX_COLOR": hexColor, "DIM": String(rootWindow.kittyDimPct), "MAXLUM": String(rootWindow.kittyMaxLum)})
        onRunningChanged: { if (!running && again) { again = false; rootWindow.syncKittyColors(); } }
    }

    // >>> aula
    // =====================================================================
    //  [07] KEYBOARD - Aula F75 Max backlight
    //       Color source (off / theme / wallpaper), 17 selectable effects, 250-color palette,
    //       one send queue to the dongle and battery polling.
    //       UI: Keyboard tab and Configuration > Auto > Keyboard colors. Needs ~/.local/bin/aula-rgb.
    // =====================================================================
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

    readonly property string kbBin: homeDir + "/.local/bin/aula-rgb"

    readonly property string kbCurrentHex: kbColorMode === 1 ? bgHex : (kbColorMode === 2 ? wpColor : kbManualHex)

    function kbValidHex(h) { return /^#[0-9A-Fa-f]{6}$/.test(h); }

    function kbModeName(id) {
        for (var i = 0; i < kbModeList.length; i++) if (kbModeList[i].id === id) return kbModeList[i].name;
        return "";
    }

    // The engine (send queue, aula-rgb processes, battery polling, color following) is modules/ModKeyboard.qml: it only exists while kbEnabled is on.
    Instantiator {
        id: kbModule
        active: rootWindow.kbEnabled
        model: 1
        delegate: ModKeyboard { host: rootWindow }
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
        saveSettings();
    }

    // Picking a color by hand turns wallpaper / theme following off
    function setKbManual(hex) {
        kbManualHex = hex;
        kbColorMode = 0;
        saveSettings();
        kbSend(kbColorArgs());
    }

    function setKbMode(id) {
        kbMode = id;
        saveSettings();               // remembered across reboots (also kept in aula-rgb's own state file)
        kbSend(kbColorArgs());
    }

    onKbEnabledChanged: {
        if (!kbEnabled && (cfgSub === "kbmodes" || cfgSub === "kbcolors")) cfgSub = "extras";     // switched off while on one of its pages
    }
    // <<< aula

    // Both color sections show every color: their own palette first, then the other one's
    function mergePalettes(first, second) {
        var seen = {};
        var out = [];
        var all = first.concat(second);
        for (var i = 0; i < all.length; i++) {
            var c = String(all[i]).toLowerCase();
            if (seen[c]) continue;
            seen[c] = true;
            out.push(c);
        }
        return out;
    }

    readonly property var accentPresets: mergePalettes(accentBase, bgBase)

    readonly property var bgPresets: mergePalettes(bgBase, accentBase)

    // =====================================================================
    //  [10] WALLPAPER COLORS & THEME SELECTION
    //       colorMode (off / accent / background / both), colors derived from the wallpaper,
    //       manual picks and applyTheme().
    // =====================================================================
    // ---- Wallpaper colors: accent and/or background can follow the wallpaper (4 combinations) ----
    readonly property int colorMode: (accentAuto ? 1 : 0) + (bgAuto ? 2 : 0)   // 0 off, 1 accent, 2 background, 3 both

    // Dark, softly tinted background made from the wallpaper's dominant color
    function bgFromColor(hex) {
        var c = Qt.color(hex);
        var h = c.hslHue;
        if (h < 0) h = 0;
        var sat = Math.min(0.9, c.hslSaturation * bgTint / 100);
        return Qt.hsla(h, sat, bgLight / 100, 1.0).toString();
    }

    function applyWallpaperColors() {
        if (wpColor === "") return;
        if (accentAuto) themeAccent = wpColor;
        if (bgAuto) bgHex = bgFromColor(wpColor);
    }

    function setColorMode(m) {
        var wantAcc = (m === 1 || m === 3);
        var wantBg = (m === 2 || m === 3);
        if (!wantAcc && accentAuto) accentHex = themeAccent.toString();   // freeze the current accent as the manual one
        accentAuto = wantAcc;
        bgAuto = wantBg;              // when switched off, bgHex simply keeps its current value
        if (wantAcc || wantBg) themeName = "";
        applyWallpaperColors();
        accentFile.reload();
        saveSettings();
    }

    // Toggle wallpaper-based accent color
    function setAccentAuto(on) {
        accentAuto = on;
        if (on) {
            themeName = "";
            lastAccentHex = "";
            accentFile.reload();
        } else {
            accentHex = themeAccent.toString();
        }
        saveSettings();
    }

    // Pick an accent color manually (turns off auto mode)
    function setManualAccent(hex) {
        accentAuto = false;
        themeName = "";
        accentHex = hex;
        themeAccent = hex;
        saveSettings();
    }

    // Preset theme (background + accent): turns off automatic accent color
    function applyTheme(t) {
        accentAuto = false;
        themeName = t.id;
        bgAuto = false;
        bgHex = t.bg;
        accentHex = t.accent;
        themeAccent = t.accent;
        kbColorMode = 1;              // keyboard stops following the wallpaper and takes the theme's color   // aula
        saveSettings();
    }

    // ---- Window borders follow the shell color (Hyprland 0.55+ Lua API: hyprctl eval "hl.config({...})") ----
    property bool borderSync: true

    function _hex2(v) { var h = Math.round(v * 255).toString(16); return h.length < 2 ? "0" + h : h; }

    function applyBorderColor() {
        if (!borderSync || !settingsLoaded) return;
        var c = themeAccent;
        var rgb = _hex2(c.r) + _hex2(c.g) + _hex2(c.b);
        borderProc.lua = "hl.config({ general = { col = { active_border = \"rgba(" + rgb + "ff)\", inactive_border = \"rgba(" + rgb + "40)\" } } })";
        if (borderProc.running) borderProc.again = true;
        else borderProc.running = true;
    }

    function setBorderSync(on) {
        borderSync = on;
        if (on) applyBorderColor();
        else borderRestoreProc.running = true;      // hyprctl reload: hyprland.lua puts its own colors back
        saveSettings();
    }

    Process {
        id: borderProc
        property string lua: ""
        property bool again: false
        command: lua === "" ? [] : ["hyprctl", "eval", lua]
        onRunningChanged: { if (!running && again) { again = false; rootWindow.applyBorderColor(); } }
    }

    Process { id: borderRestoreProc; command: ["hyprctl", "reload"] }

    // themeAccent animates for 600 ms: only send once it has settled
    Timer { id: borderDebounce; interval: 300; repeat: false; onTriggered: rootWindow.applyBorderColor() }

    // #####################################################################
    // #  PART 03 / Core03SettingsFile
    // #    [11] SETTINGS FILE
    // #    [12] BRIGHTNESS
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias brightnessSetProc: brightnessSetProc
    property alias brightnessApplyTimer: brightnessApplyTimer
    property alias updateCcProc: updateCcProc

    // =====================================================================
    //  [11] SETTINGS FILE
    //       Saving and loading is services/SettingsService.qml (one table line per setting). What the shell does once the file is read is here.
    // =====================================================================
    SettingsService {
        id: settingsService
        host: rootWindow
        onLoaded: {
            settingsLoaded = true;
            lastAccentHex = "";
            if (!accentAuto) themeAccent = accentHex;
            borderDebounce.restart();
            accentFile.reload();   // always: the extracted wallpaper color is needed for the Auto tab and for switching modes
            kbPoke();   // (does nothing while the keyboard feature is off)   // aula
            rootWindow.initBrightness();
            rootWindow.secretsProbe();
        }
    }

    function saveSettings() { settingsService.save(); }

    // =====================================================================
    //  [11b] SECRETS (libsecret / secret-tool)
    //        The Navidrome password is kept in the system keyring (GNOME Keyring, KWallet, KeePassXC ... any Secret Service),
    //        under  service=quickshell-island  account=navidrome.  Without `secret-tool` the old behaviour stays:
    //        the password is written to the config file as plain text (and Config > Connections says so).
    //        An old plain-text password found in the config file is moved into the keyring on the first start, then removed from the file.
    // =====================================================================
    property bool secretToolOk: false        // secret-tool exists and the keyring answered
    property bool secretChecked: false       // the probe has finished
    property string secretSaved: ""          // what the keyring holds right now

    function secretsProbe() { if (!secretProbeProc.running) secretProbeProc.running = true; }

    Process {
        id: secretProbeProc
        command: ["bash", "-c",
            "command -v secret-tool >/dev/null 2>&1 || { echo MISSING; exit 0; };" +
            "v=$(timeout 8 secret-tool lookup service quickshell-island account navidrome 2>/dev/null); rc=$?;" +
            "if [ \"$rc\" = 0 ] && [ -n \"$v\" ]; then echo FOUND; printf '%s' \"$v\";" +
            "elif [ \"$rc\" = 0 ] || [ \"$rc\" = 1 ]; then echo NONE; else echo ERROR; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                var t = this.text;
                var nl = t.indexOf("\n");
                var head = (nl < 0 ? t : t.substring(0, nl)).trim();
                var body = nl < 0 ? "" : t.substring(nl + 1).replace(/[\r\n]/g, "");
                rootWindow.secretChecked = true;
                if (head === "FOUND") {
                    rootWindow.secretToolOk = true;
                    rootWindow.secretSaved = body;
                    if (rootWindow.navidromePass !== body) rootWindow.navidromePass = body;
                    rootWindow.saveSettings();                       // drops a legacy plain-text password from the file
                } else if (head === "NONE") {
                    rootWindow.secretToolOk = true;
                    // nothing in the keyring yet: a password left over in the file moves in now
                    if (rootWindow.navidromePass !== "") rootWindow.secretStore(rootWindow.navidromePass);
                    rootWindow.saveSettings();
                } else {
                    rootWindow.secretToolOk = false;                 // MISSING or ERROR (no keyring running): plain text file as before
                }
            }
        }
    }

    function secretStore(value) {
        if (!secretToolOk) return;
        secretSaved = value;
        secretStoreProc.value = value;
        secretStoreProc.running = false;
        secretStoreProc.running = true;
    }

    Process {
        id: secretStoreProc
        property string value: ""
        environment: ({"SECRET_VALUE": value})
        command: ["bash", "-c",
            "if [ -z \"$SECRET_VALUE\" ]; then timeout 10 secret-tool clear service quickshell-island account navidrome; " +
            "else printf '%s' \"$SECRET_VALUE\" | timeout 10 secret-tool store --label='Quickshell (Navidrome)' service quickshell-island account navidrome; fi"]
        onExited: (code, status) => {
            if (code !== 0) {
                // the keyring refused (locked / not running): keep the password in the config file instead, and say so
                rootWindow.secretToolOk = false;
                rootWindow.saveSettings();
                rootWindow.pushNotification("Quickshell", I18n.tr("Could not save the password in the keyring"),
                                            I18n.tr("It is kept in the config file as plain text until the keyring works again."), true);
            }
        }
    }

    // =====================================================================
    //  [12] BRIGHTNESS
    //       Real backlight through brightnessctl, or software dimming (hyprsunset) when there is no backlight.
    // =====================================================================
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
                if (first) rootWindow.initBrightness();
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
        if (!settingsLoaded || !backlightChecked) return;
        if (!hasBacklight) {
            brightnessText = softBrightness.toString();
            if (softBrightness < 100) applyBrightness(softBrightness);
        }
        if (nightLight) nightInitTimer.start();
    }

    function applyBrightness(v) {
        v = Math.round(v);
        // Errors are written to /tmp/qs_brightness.log so a failure can be diagnosed
        if (hasBacklight) {
            brightnessSetProc.cmd = "brightnessctl -c backlight set " + v + "% >/tmp/qs_brightness.log 2>&1";
        } else {
            // if hyprsunset isn't running, start it first and give it time to open its socket, then set gamma
            brightnessSetProc.cmd =
                "if ! pgrep -x hyprsunset >/dev/null; then setsid hyprsunset >/tmp/qs_brightness.log 2>&1 </dev/null & sleep 1; fi; " +
                "hyprctl hyprsunset gamma " + v + " >>/tmp/qs_brightness.log 2>&1";
        }
        Qt.callLater(function() { brightnessSetProc.running = true; });
    }

    function setBrightness(v) {
        var lo = hasBacklight ? 1 : 20;   // in software mode, don't let the screen go fully black
        var next = Math.max(lo, Math.min(100, Math.round(v)));
        brightnessText = next.toString();
        if (!brightnessApplyTimer.running) brightnessApplyTimer.start();
        showOsdFor("brightness");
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
                rootWindow.saveSettings();
            }
            rootWindow.applyBrightness(v);
        }
    }

    // =====================================================================
    //  [13] NOTIFICATIONS, TOASTS & OSD
    //       Notification server with fallback monitor, history, toast stack with timers, DND
    //       and the volume / brightness OSD.
    // =====================================================================

    // ---- Notifications live in services/NotificationService.qml. pushNotification() stays here: the whole shell calls it. ----
    readonly property alias notifications: notificationService
    NotificationService { id: notificationService; host: rootWindow }

    function pushNotification(app, summary, body, crit) { notifications.push(app, summary, body, crit); }

    function pad(n) { return n < 10 ? "0" + n : "" + n; }

    // #####################################################################
    // #  PART 04 / Core04LiveStatus
    // #    [14] LIVE STATUS
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias transientReadyTimer: transientReadyTimer
    property alias expandHoldTimer: expandHoldTimer
    property alias expandReadyTimer: expandReadyTimer
    property alias transientHoldTimer: transientHoldTimer
    property alias osdTimer: osdTimer
    property alias winCountDebounce: winCountDebounce
    property alias winCountProc: winCountProc
    property alias winPollCalmTimer: winPollCalmTimer

    // ---- OSD (when volume / brightness changes, the island briefly turns into a slider) ----
    property bool osdVisible: false

    property string osdKind: "volume"

    property bool volInit: false

    readonly property bool anyPanel: launcherVisible || ccVisible || powerVisible

    // A toast / OSD first makes the island slide in; the island only morphs into it once the pill is on screen
    // (immediately if the pill is already there). transientWanted drives the slide, showToast / showOsd the morph.
    readonly property bool transientWanted: (notifications.hasToast || osdVisible) && !anyPanel

    property bool transientReady: false

    onTransientWantedChanged: {
        if (transientWanted) {
            var w = pillWaitMs();
            if (w > 0) { transientReadyTimer.interval = w + 500; transientReadyTimer.restart(); }
            else { transientReadyTimer.stop(); transientReady = true; }
        } else {
            transientReadyTimer.stop();
            transientReady = false;
        }
    }

    Timer { id: transientReadyTimer; interval: 20; repeat: false; onTriggered: rootWindow.transientReady = rootWindow.transientWanted }

    readonly property bool showToast: notifications.hasToast && !anyPanel && transientReady

    readonly property bool showOsd: osdVisible && !anyPanel && !notifications.hasToast && transientReady

    // Expanded layout (shortcut): same idea, the pill slides in first, then the island grows
    property bool expandReady: false

    // Auto-hide: when the expanded layout is closed, the island first morphs back into the pill and only then slides away
    // (without this it started to slide out while still big).
    property bool expandHold: false

    onIslandExpandedByShortcutChanged: {
        if (islandExpandedByShortcut) {
            expandHoldTimer.stop();
            expandHold = false;
            var w = pillWaitMs();
            if (w > 0) { expandReadyTimer.interval = w + 500; expandReadyTimer.restart(); }
            else { expandReadyTimer.stop(); expandReady = true; }
        } else {
            expandReadyTimer.stop();
            if (expandReady && autoHideIsland) { expandHold = true; expandHoldTimer.restart(); }
            expandReady = false;
        }
    }

    Timer { id: expandHoldTimer; interval: morphMs + fxOutMs + 80; repeat: false; onTriggered: rootWindow.expandHold = false }

    Timer { id: expandReadyTimer; interval: 20; repeat: false; onTriggered: rootWindow.expandReady = rootWindow.islandExpandedByShortcut }

    // Toast / OSD just ended: keep the island on screen (and on the overlay layer) until it has shrunk back
    readonly property bool transientOn: showToast || showOsd

    property bool transientHold: false

    onTransientOnChanged: {
        if (transientOn) { transientHoldTimer.stop(); transientHold = false; }
        else if (!anyPanel) { transientHold = true; transientHoldTimer.restart(); }
    }

    Timer { id: transientHoldTimer; interval: morphMs + fxOutMs + 80; repeat: false; onTriggered: rootWindow.transientHold = false }

    function showOsdFor(kind) {
        // the control center's General tab already has the volume and brightness sliders: no extra indicator there
        if (ccVisible && ccTab === "main") return;
        // no volume / brightness indicator while the lock screen is up, opening or closing (not queued, just skipped)
        if (screenLock.lockActive || screenLock.lockUiUp) return;
        osdKind = kind;
        osdVisible = true;
        osdTimer.restart();
    }

    Timer { id: osdTimer; interval: 1400; repeat: false; onTriggered: rootWindow.osdVisible = false }

    // =====================================================================
    //  [14] LIVE STATUS
    //       Workspaces, clock, media state, action queue, Wi-Fi / Bluetooth state and CPU / RAM / GPU usage.
    // =====================================================================
    // ---- Workspaces: occupied ones in Hyprland (excluding special workspaces), sorted ----
    readonly property var workspaceIds: {
        var v = Hyprland.workspaces.values;
        var ids = [];
        for (var i = 0; i < v.length; i++) if (v[i].id > 0) ids.push(v[i].id);
        ids.sort(function(a, b) { return a - b; });
        return ids;
    }

    // ---- Clock / date ----
    property string dateText: ""

    property string fullDateText: ""

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            var date = new Date();
            currentTimeText = pad(date.getHours()) + ":" + pad(date.getMinutes());
            dayText = _dayNames[date.getDay()];
            dateText = _dayNamesEn[date.getDay()] + ", " + _monthNamesEn[date.getMonth()] + " " + date.getDate();
            fullDateText = date.getDate() + " " + _monthNamesUp[date.getMonth()] + " " + date.getFullYear();
            // The clock only shows minutes: sleep until the start of the next minute
            interval = 60000 - (date.getSeconds() * 1000 + date.getMilliseconds()) + 30;
        }
    }

    // ---- Windows on every monitor's current workspace (for the auto-hide island: visible only on an empty desktop) ----
    // How close a window may come to the island before the island hides (px below the idle pill / sideways margin)
    readonly property int nearTop: Math.round(40 * uiScale) + 14

    readonly property int nearHalfW: Math.round(50 * uiScale) + 40

    property var winCounts: ({})

    property bool winCountsKnown: false

    property bool winCountAgain: false

    Process {
        id: winCountProc
        // For every monitor: how many windows on its current workspace reach into the zone around the island
        // (the island's footprint plus a margin). 0 = nothing close, so the auto-hide island stays visible.
        command: ["bash", "-c",
            "m=$(hyprctl -j monitors 2>/dev/null); c=$(hyprctl -j clients 2>/dev/null);" +
            "[ -n \"$m\" ] && [ -n \"$c\" ] || exit 0;" +
            "jq -rn --argjson m \"$m\" --argjson c \"$c\" --argjson top " + rootWindow.nearTop + " --argjson hw " + rootWindow.nearHalfW + " '" +
            "$m[] | . as $mon | (($mon.width / $mon.scale) / 2 + $mon.x) as $cx | [$mon.name, ([$c[] | " +
            "select(.mapped and (.hidden | not) and .workspace.id == $mon.activeWorkspace.id and .monitor == $mon.id) | " +
            "select((.at[1] - $mon.y) < $top and (.at[1] + .size[1] - $mon.y) > 0 and .at[0] < ($cx + $hw) and (.at[0] + .size[0]) > ($cx - $hw))] | length)] | @tsv' 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var map = {};
                var ok = false;
                var lines = this.text.trim().split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var p = lines[i].split("\t");
                    if (p.length >= 2 && p[0] !== "") { map[p[0]] = parseInt(p[1]) || 0; ok = true; }
                }
                if (ok) { rootWindow.winCounts = map; rootWindow.winCountsKnown = true; }
                if (rootWindow.winCountAgain) { rootWindow.winCountAgain = false; winCountDebounce.restart(); }
            }
        }
    }

    Timer {
        id: winCountDebounce
        interval: 60
        repeat: false
        onTriggered: {
            if (!rootWindow.autoHideIsland || rootWindow.islandHoverOnly) return;   // fixed / hidden mode never look at the counts: no process at all
            rootWindow.winPollNow();
        }
    }

    // ---- In-process window count (no bash / hyprctl / jq: nothing is forked) ----
    // Quickshell keeps a Hyprland IPC connection open anyway. refreshToplevels() / refreshMonitors() ask Hyprland for fresh data over
    // that socket; the answer arrives asynchronously (a few ms), so the counts are computed a moment later from `lastIpcObject`.
    // If this Quickshell build has no such data, winNativeOk turns false and the old bash/hyprctl/jq process (winCountProc) is used.
    property bool winNativeOk: typeof Hyprland.refreshToplevels === "function" && typeof Hyprland.refreshMonitors === "function"

    function winPollProcRun() {
        if (!winCountProc.running) winCountProc.running = true; else winCountAgain = true;
    }

    function winPollNow() {
        if (!winNativeOk) { winPollProcRun(); return; }
        Hyprland.refreshToplevels();
        Hyprland.refreshMonitors();
        winComputeTimer.restart();
    }

    Timer { id: winComputeTimer; interval: 40; repeat: false; onTriggered: rootWindow.winCompute() }

    function winCompute() {
        var mons = Hyprland.monitors ? Hyprland.monitors.values : null;
        var tls = Hyprland.toplevels ? Hyprland.toplevels.values : null;
        if (!mons || !tls || mons.length === 0) return;
        var top = nearTop, hw = nearHalfW;
        var map = {};
        var ok = false;
        var noData = 0;
        for (var i = 0; i < mons.length; i++) {
            var mo = mons[i].lastIpcObject;
            if (!mo || mo.width === undefined) continue;
            var scale = mo.scale || 1;
            var cx = (mo.width / scale) / 2 + mo.x;
            var awid = mo.activeWorkspace ? mo.activeWorkspace.id : -1000000;
            var n = 0;
            for (var j = 0; j < tls.length; j++) {
                var o = tls[j].lastIpcObject;
                if (!o || !o.at || !o.size) { noData++; continue; }
                if (!o.mapped || o.hidden) continue;
                if (!o.workspace || o.workspace.id !== awid || o.monitor !== mo.id) continue;
                if ((o.at[1] - mo.y) < top && (o.at[1] + o.size[1] - mo.y) > 0
                        && o.at[0] < (cx + hw) && (o.at[0] + o.size[0]) > (cx - hw)) n++;
            }
            map[mo.name] = n;
            ok = true;
        }
        // windows exist but none carries geometry: this Quickshell build does not provide it -> old process path
        if (tls.length > 0 && noData >= tls.length * Math.max(1, mons.length)) {
            winNativeOk = false;
            winPollProcRun();
            return;
        }
        if (ok) { winCounts = map; winCountsKnown = true; }
    }

    Timer { running: true; interval: 500; repeat: false; onTriggered: winCountDebounce.restart() }

    onAutoHideIslandChanged: { if (autoHideIsland) winPoke(); }
    onIslandHoverOnlyChanged: { if (!islandHoverOnly) winPoke(); }

    // A Hyprland event that may move windows: look now, and keep looking quickly for a few seconds (a window may still be dragged)
    property bool winPollFast: false

    function winPoke() {
        if (!autoHideIsland || islandHoverOnly) return;
        winCountDebounce.restart();
        winPollFast = true;
        winPollCalmTimer.restart();
    }

    Timer { id: winPollCalmTimer; interval: 6000; repeat: false; onTriggered: rootWindow.winPollFast = false }

    // Windows can also be dragged / resized without a Hyprland event, so look again every so often (hidden mode only):
    // every 0.6 s right after activity, every 1.5 s when things are quiet.
    Timer { running: rootWindow.autoHideIsland && !rootWindow.islandHoverOnly; interval: rootWindow.winPollFast ? 600 : 1500; repeat: true; onTriggered: winCountDebounce.restart() }

    // ---- Weather and system numbers: services/WeatherService.qml, services/SystemStatsService.qml ----
    readonly property alias weather: weatherService
    readonly property alias sysStats: sysStatsService
    WeatherService { id: weatherService; host: rootWindow }
    SystemStatsService { id: sysStatsService; host: rootWindow }

    // ---- Media state (tracked continuously for the island indicator) ----
    property string mediaStatus: ""

    function parseTime(t) {
        var p = String(t).split(":");
        var s = 0;
        for (var i = 0; i < p.length; i++) s = s * 60 + (parseInt(p[i]) || 0);
        return s;
    }

    function mediaCmd(action) {
        return serverMode ? "playerctl -p navidrome-client,%any " + action : "playerctl " + action;
    }

    // ---- Command queue: so commands don't overwrite each other on rapid clicks ----
    property var actionQueue: []

    property bool actionBusy: false

    // #####################################################################
    // #  PART 05 / Core05LiveStatusMore
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias actionProc: actionProc
    property alias ccStatusProc: ccStatusProc
    property alias ccResetTimer: ccResetTimer
    property alias statusRefreshTimer: statusRefreshTimer

    function runAction(cmd, detached) {
        actionQueue.push({ cmd: cmd, detached: detached === true });
        if (!actionBusy) startNextAction();
    }

    function startNextAction() {
        if (actionQueue.length === 0) { actionBusy = false; return; }
        actionBusy = true;
        var a = actionQueue.shift();
        actionProc.detached = a.detached;
        actionProc.cmd = a.cmd;
        Qt.callLater(function() { actionProc.running = true; });
    }

    Process {
        id: actionProc
        property string cmd: ""
        property bool detached: false
        environment: ({ "QS_CMD": cmd })
        command: cmd === "" ? [] : (detached
            ? ["bash", "-c", "setsid -f bash -c \"$QS_CMD\" >/dev/null 2>&1"]
            : ["bash", "-c", cmd])
        onRunningChanged: { if (!running && rootWindow.actionBusy) rootWindow.startNextAction(); }
    }

    // ---- Wi-Fi / Bluetooth state ----
    property bool wifiOn: false

    property bool hasWifi: true

    property bool ethOn: false

    property string wifiSsid: ""

    property bool btOn: false

    property string btDevice: ""

    Process {
        id: ccStatusProc
        running: true
        command: ["bash", "-c",
            "echo \"haswifi=$(nmcli -t -f type device status 2>/dev/null | grep -qx wifi && echo yes || echo no)\";" +
            "echo \"eth=$(nmcli -t -f type,state device status 2>/dev/null | grep -q '^ethernet:connected' && echo yes || echo no)\";" +
            "echo \"wifi=$(nmcli radio wifi 2>/dev/null)\";" +
            "echo \"ssid=$(nmcli -t -f active,ssid dev wifi list --rescan no 2>/dev/null | grep '^yes' | head -n1 | cut -d: -f2- | sed 's/\\\\//g')\";" +
            "echo \"bt=$(bluetoothctl show 2>/dev/null | awk '/Powered:/{print $2}')\";" +
            "echo \"btdev=$(bluetoothctl devices Connected 2>/dev/null | grep '^Device' | head -n1 | cut -d' ' -f3-)\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.split("\n");
                for (var i = 0; i < lines.length; i++) {
                    var idx = lines[i].indexOf("=");
                    if (idx < 0) continue;
                    var k = lines[i].substring(0, idx).trim();
                    var v = lines[i].substring(idx + 1).trim();
                    if (k === "haswifi") hasWifi = (v === "yes");
                    else if (k === "eth") ethOn = (v === "yes");
                    else if (k === "wifi") wifiOn = (v === "enabled");
                    else if (k === "ssid") wifiSsid = v;
                    else if (k === "bt") btOn = (v === "yes");
                    else if (k === "btdev") btDevice = v;
                }
            }
        }
    }

    Timer { interval: 5000; repeat: true; running: ccVisible; onTriggered: { if (!ccStatusProc.running) ccStatusProc.running = true; } }

    Timer { id: statusRefreshTimer; interval: 900; repeat: false; onTriggered: ccStatusProc.running = true }

    Timer {
        id: ccResetTimer
        interval: fxOutMs + 80
        repeat: false
        onTriggered: { if (!rootWindow.ccVisible && !rootWindow.animPreviewing) { rootWindow.ccTab = "main"; rootWindow.notifDetail = null; rootWindow.notifDetailFromToast = false; } }
    }

    onCcVisibleChanged: {
        if (!ccVisible) {
            sysStats._lastCpuTotal = 0;
            // reset to the General tab only once the old content has really left (otherwise its buttons would play their exit animation)
            ccResetTimer.restart();
        } else {
            ccResetTimer.stop();
            notifications.unread = 0;
            pickPhrase();   // a new random phrase every time the control center opens
        }
    }

    // #####################################################################
    // #  PART 06 / Core06ControlCenterBackends
    // #    [15] CONTROL CENTER BACKENDS
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias nightInitTimer: nightInitTimer
    property alias savePhrasesDebounce: savePhrasesDebounce
    property alias savePhrasesProc: savePhrasesProc
    property alias volumeSetProc: volumeSetProc
    property alias volumeApplyTimer: volumeApplyTimer
    property alias appRefreshDebounce: appRefreshDebounce
    property alias volumeDebounce: volumeDebounce

    // =====================================================================
    //  [15] CONTROL CENTER BACKENDS
    //       Phrases tab data, volume control, quick-setting tiles (Wi-Fi, Bluetooth, night light ...) and power menu entries.
    // =====================================================================
    // ---- Phrases: words / sentences managed in the "Phrases" tab, one random one is shown under Notifications ----
    property var phrases: []

    property string ccPhrase: ""

    function pickPhrase() {
        if (phrases.length === 0) { ccPhrase = ""; return; }
        var i = Math.floor(Math.random() * phrases.length);
        if (phrases.length > 1 && phrases[i] === ccPhrase) i = (i + 1) % phrases.length;
        ccPhrase = phrases[i];
    }

    function addPhrase(t) {
        t = String(t).replace(/[\r\n]+/g, " ").trim();
        if (t === "") return;
        if (phrases.indexOf(t) >= 0) return;
        phrases = phrases.concat([t]);
        savePhrases();
        if (ccPhrase === "") pickPhrase();
    }

    function removePhrase(i) {
        if (i < 0 || i >= phrases.length) return;
        var a = phrases.slice();
        a.splice(i, 1);
        phrases = a;
        savePhrases();
        if (a.indexOf(ccPhrase) < 0) pickPhrase();
    }

    function savePhrases() { savePhrasesDebounce.restart(); }

    Timer {
        id: savePhrasesDebounce
        interval: 200
        repeat: false
        onTriggered: {
            if (savePhrasesProc.running) { restart(); return; }
            savePhrasesProc.data = rootWindow.phrases.join("\n");
            savePhrasesProc.running = true;
        }
    }

    Process {
        id: savePhrasesProc
        property string data: ""
        command: ["bash", "-c", "mkdir -p \"$HOME/.config\" && printf '%s\\n' \"$PHRASE_DATA\" > \"$HOME/.config/qs_phrases.txt\""]
        environment: ({"PHRASE_DATA": data})
    }

    Process {
        id: loadPhrasesProc
        running: true
        command: ["bash", "-c", "cat \"$HOME/.config/qs_phrases.txt\" 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                var arr = this.text.split("\n").map(function(x) { return x.trim(); }).filter(function(x) { return x !== ""; });
                rootWindow.phrases = arr;
                rootWindow.pickPhrase();
            }
        }
    }

    // ---- Volume ----
    // pactl events can arrive back to back: collapse into a single read
    Timer {
        id: volumeDebounce
        interval: 40
        repeat: false
        onTriggered: {
            if (volumeProc.running) { restart(); return; }
            volumeProc.running = true;
        }
    }

    // App list: /usr/bin change events arrive in bursts; merge them and scan once
    property real appListScanMs: 0

    Timer { id: appRefreshDebounce; interval: 1500; repeat: false; onTriggered: appListProc.running = true }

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
            volumeSetProc.cmd = "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume @DEFAULT_AUDIO_SINK@ " + rootWindow.volumeValue + "%";
            Qt.callLater(function() { volumeSetProc.running = true; });
        }
    }

    function setVolume(v) {
        volumeValue = Math.max(0, Math.min(100, Math.round(v)));
        volumeMuted = false;
        currentVolumeText = "%" + volumeValue;
        if (!volumeApplyTimer.running) volumeApplyTimer.start();
        showOsdFor("volume");
    }

    function changeVolume(delta) { setVolume(volumeValue + delta); }

    function toggleMute() {
        volumeMuted = !volumeMuted;
        runAction("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle");
        showOsdFor("volume");
    }

    function volumeIcon() {
        if (volumeMuted || volumeValue <= 0) return "󰖁";
        if (volumeValue < 34) return "󰕿";
        if (volumeValue < 67) return "󰖀";
        return "󰕾";
    }

    // ---- Quick settings tiles ----
    property bool nightLight: false

    property int nightTemp: 4000

    function tileOn(id) {
        switch (id) {
        case "wifi": return hasWifi ? wifiOn : ethOn;
        case "bt": return btOn;
        case "dnd": return notifications.dnd;
        case "night": return nightLight;
        case "ada": return autoHideIsland;
        case "wpaccent": return accentAuto;
        }
        return false;
    }

    function tileIcon(id) {
        switch (id) {
        case "wifi": return !hasWifi ? "󰈀" : (wifiOn ? "󰖩" : "󰖪");
        case "bt": return btOn ? "󰂯" : "󰂲";
        case "dnd": return notifications.dnd ? "󰂛" : "󰂚";
        case "night": return "󰖔";
        case "ada": return autoHideIsland ? "󰈉" : "󰈈";
        case "wpaccent": return "󰸉";
        }
        return "";
    }

    function tileSub(id) {
        switch (id) {
        case "wifi": if (!hasWifi) return ethOn ? I18n.tr("Connected") : I18n.tr("Not connected"); return !wifiOn ? I18n.tr("Off") : (wifiSsid !== "" ? wifiSsid : I18n.tr("On"));
        case "bt": return !btOn ? I18n.tr("Off") : (btDevice !== "" ? btDevice : I18n.tr("On"));
        case "dnd": return notifications.dnd ? I18n.tr("On") : I18n.tr("Off");
        case "night": return nightLight ? nightTemp + "K" : "Off";
        case "ada": return !autoHideIsland ? "Fixed" : (islandHoverOnly ? "Hidden (hover)" : "Auto-hide");
        case "wpaccent": return accentAuto ? "On" : (themeName !== "" ? "Theme" : "Off");
        }
        return "";
    }

    function tileLabel(m) {
        if (m.id === "wifi") return hasWifi ? "Wi-Fi" : "Ethernet";
        return m.label;
    }

    // Pill mode: "fixed" (always there, reserves space), "auto" (auto-hide) or "hidden" (only on hover).
    function setIslandMode(m) {
        if (m === "fixed") { autoHideIsland = false; islandHoverOnly = false; }
        else if (m === "auto") { autoHideIsland = true; islandHoverOnly = false; }
        else if (m === "hidden") { autoHideIsland = true; islandHoverOnly = true; }
        else return;
        saveSettings();
    }

    // Fixed -> Auto-hide -> Hidden (only on hover) -> Fixed   (control center tile and the ISLAND_MODE fifo command)
    function cycleIslandMode() {
        if (!autoHideIsland) setIslandMode("auto");
        else if (!islandHoverOnly) setIslandMode("hidden");
        else setIslandMode("fixed");
    }

    function tileTap(id) {
        switch (id) {
        case "wifi": if (hasWifi) toggleWifi(); else tileAlt("wifi"); break;
        case "bt": toggleBluetooth(); break;
        case "dnd": notifications.dnd = !notifications.dnd; saveSettings(); break;
        case "night": toggleNightLight(); break;
        case "ada": cycleIslandMode(); break;
        case "wpaccent": setAccentAuto(!accentAuto); break;
        }
    }

    // Right click: settings app for Wi-Fi/BT, change temperature for Night Light
    function tileAlt(id) {
        if (id === "wifi") {
            ccVisible = false;
            runAction("command -v nm-connection-editor >/dev/null && exec nm-connection-editor", true);
        } else if (id === "bt") {
            ccVisible = false;
            runAction("command -v blueman-manager >/dev/null && exec blueman-manager", true);
        } else if (id === "night") {
            var temps = [5000, 4500, 4000, 3500, 3000];
            var i = temps.indexOf(nightTemp);
            nightTemp = temps[(i + 1) % temps.length];
            if (nightLight) applyNightLight();
        }
    }

    function toggleWifi() {
        var n = !wifiOn;
        wifiOn = n;
        runAction("nmcli radio wifi " + (n ? "on" : "off"));
        statusRefreshTimer.restart();
    }

    function toggleBluetooth() {
        var n = !btOn;
        btOn = n;
        runAction(n ? "rfkill unblock bluetooth 2>/dev/null; bluetoothctl power on" : "bluetoothctl power off");
        statusRefreshTimer.restart();
    }

    function applyNightLight() {
        runAction("pgrep -x hyprsunset >/dev/null || { setsid hyprsunset >/dev/null 2>&1 & sleep 0.4; }; " +
                  "hyprctl hyprsunset temperature " + (nightLight ? nightTemp : 6500));
    }

    function toggleNightLight() {
        nightLight = !nightLight;
        applyNightLight();
        saveSettings();
    }

    Timer { id: nightInitTimer; interval: 900; repeat: false; onTriggered: rootWindow.applyNightLight() }

    // The shell has its own lock screen now (Overlays.qml > LockScreen, state in Core.qml > Core17LockClipboard): hyprlock is not used any more.
    function lockScreen() {
        screenLock.lockStart();
    }

    function powerActivate(i) {
        powerVisible = false;
        if (i === 2) logoutProc.running = true;
        else if (i === 3) lockScreen();
        else runAction(i === 0 ? "systemctl poweroff" : "systemctl reboot", true);
    }

    // #####################################################################
    // #  PART 07 / Core07Launcher
    // #    [16] LAUNCHER
    // #    [17] CONTROL CENTER TABS
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias launcherGuardTimer: launcherGuardTimer
    property alias launcherUnlockTimer: launcherUnlockTimer

    // =====================================================================
    //  [16] LAUNCHER
    //       Query handling, app list with usage ordering and result ranking (matchScore).
    // =====================================================================
    // ---- Launcher: real app names + icons + usage ordering ----
    property string launcherQuery: ""

    property bool wpModePrev: false

    // "w/" mode: rescan folders on every entry (and every time the launcher opens)
    onLauncherQueryChanged: {
        if (launcherIsNavi) naviSearchTimer.restart(); else naviSearchTimer.stop();
        var isW = launcherQuery.trim().startsWith("w/");
        if (isW && !wpModePrev) rescanWallpaperDirs();
        wpModePrev = isW;
    }

    onLauncherVisibleChanged: {
        if (launcherVisible) {
            // lock typing from the very first moment (before the island even starts to open), not only once launcherOn is true
            launcherInputLocked = true;
            launcherGuard = true;
            launcherGuardTimer.restart();
            if (launcherQuery.trim().startsWith("w/")) rescanWallpaperDirs();
        } else {
            launcherPrefill = "";
            naviSearchTimer.stop();
            // a search done from the launcher does not stay in the Navidrome tab ("Search: ..." title, result list)
            if (naviSearchUsed) { naviSearchUsed = false; if (navidrome) navidrome.clearSearch(); }
            wpModePrev = false;
            launcherUnlockTimer.stop();
            launcherGuardTimer.stop();
            launcherInputLocked = false;
            launcherGuard = false;
        }
    }

    readonly property var launcherResults: buildLauncherResults(launcherQuery)

    // Typing is ignored while the island is still morphing open: results changing mid-animation made the bar glitch.
    property bool launcherInputLocked: false

    Timer {
        id: launcherUnlockTimer
        interval: Math.max(0, rootWindow.morphMs + 50 - 70)     // 70 ms shorter than before
        repeat: false
        onTriggered: rootWindow.launcherInputLocked = false
    }

    // Failsafe: whatever happens, typing is unlocked again after this long, so it can never stay locked forever
    property bool launcherGuard: false

    Timer {
        id: launcherGuardTimer
        interval: rootWindow.morphMs + rootWindow.slideMs + 800
        repeat: false
        onTriggered: { rootWindow.launcherGuard = false; rootWindow.launcherInputLocked = false; }
    }

    function matchScore(q, name, id, generic) {
        if (name.indexOf(q) === 0) return 100;
        if (name.indexOf(" " + q) >= 0) return 80;
        if (name.indexOf(q) >= 0) return 60;
        if (id.indexOf(q) >= 0) return 40;
        if (generic.indexOf(q) >= 0) return 30;
        return -1;
    }

    function buildLauncherResults(qRaw) {
        var qOriginal = qRaw.trim();

        // "\" prefix: jump straight to a control center tab (e.g. \colors, \server, \picker)
        if (qOriginal.charAt(0) === "\\") return ccTabResults(qOriginal.substring(1).trim().toLowerCase());

        // If it starts with w/, list the folders under ~/Wallpapers
        if (qOriginal.startsWith("w/")) {
            var filterText = qOriginal.substring(2).trim().toLowerCase();
            var results = [];

            // "w/live": the Steam workshop wallpapers (appid 431960)
            if (filterText === "" || "live".indexOf(filterText) === 0) {
                results.push({
                    kind: "wp_live",
                    key: "wp_live",
                    name: I18n.tr("Live wallpapers"),
                    sub: "Steam Workshop (431960)",
                    icon: "preferences-desktop-wallpaper",
                    entry: null,
                    exec: "live",
                    rank: 110
                });
            }

            // ~/Downloads can be chosen too (w/down). Its images and mp4 files then fill the picker, like any other folder.
            if (filterText === "" || "downloads".indexOf(filterText) === 0) {
                results.push({
                    kind: "wp_dir",
                    key: "wp_dir_downloads",
                    name: I18n.tr("Wallpaper: ") + "Downloads",
                    sub: "~/Downloads",
                    icon: "󰸉",
                    entry: null,
                    exec: "Downloads",
                    path: Quickshell.env("HOME") + "/Downloads",
                    rank: 100
                });
            }

            for (var i = 0; i < wallpaperSubfolders.length; i++) {
                var folderName = wallpaperSubfolders[i];
                if (filterText === "" || folderName.toLowerCase().includes(filterText)) {
                    results.push({
                        kind: "wp_dir",
                        key: "wp_dir_" + folderName,
                        name: I18n.tr("Wallpaper: ") + folderName,
                        sub: "~/wallpapers/" + folderName,
                        icon: "󰸉",
                        entry: null,
                        exec: folderName,
                        rank: 100
                    });
                }
            }

            return results;
        }

        // "m/" + words: Navidrome music search (songs and albums)
        if (/^m\//i.test(qOriginal)) return naviResults();

        // "clipboard" / "clip" (optionally followed by a filter word): the last clipLauncherCount copied texts
        var cm = /^(clipboard|clip)(?:\s+(.*))?$/i.exec(qOriginal);
        if (cm) return clipboardResults((cm[2] || "").trim().toLowerCase());

        var q = qOriginal.toLowerCase();
        var entries = DesktopEntries.applications.values;
        var out = [];
        var known = {};
        for (var i = 0; i < entries.length; i++) {
            var e = entries[i];
            if (e.noDisplay) continue;
            var id = e.id || "";
            var lid = id.toLowerCase();
            known[lid] = true;
            if (e.command && e.command.length > 0) known[String(e.command[0]).split("/").pop().toLowerCase()] = true;
            var use = appUsageCount[id] || 0;
            var score = 0;
            if (q === "") {
                if (use <= 0) continue;
            } else {
                score = matchScore(q, (e.name || "").toLowerCase(), lid, (e.genericName || "").toLowerCase());
                if (score < 0) continue;
            }
            out.push({ kind: "app", key: id, name: e.name || id, sub: e.genericName || e.comment || id,
                       icon: e.icon || "", entry: e, exec: "", rank: score + Math.min(use * 2, 30) + (q === "" ? use : 0) });
        }
        if (q !== "") {
            // built-in Config app: type "config" in the launcher
            var cs = matchScore(q, "config", "shell-config", "settings configuration preferences appearance ayarlar");
            if (cs >= 0) out.push({ kind: "config_app", key: "shell_config", name: "Config", sub: I18n.tr("Shell settings"), icon: "preferences-system",
                                    entry: null, exec: "", rank: cs + 25 });
            for (var j = 0; j < appList.length; j++) {
                var a = appList[j];
                var la = a.filename.toLowerCase();
                if (known[la]) continue;
                var s = matchScore(q, a.name.toLowerCase(), la, "");
                if (s < 0) continue;
                var u2 = appUsageCount[a.filename] || 0;
                out.push({ kind: "bin", key: a.filename, name: a.name, sub: "command", icon: "", entry: null,
                           exec: a.exec, rank: s - 10 + Math.min(u2 * 2, 30) });
            }
        }
        out.sort(function(x, y) { return (y.rank - x.rank) || x.name.localeCompare(y.name); });
        return out.slice(0, q === "" ? 5 : 40);
    }

    // ---- music mode: "m/" + words searches Navidrome while you type (results come from navidrome.items) ----
    readonly property bool launcherIsNavi: /^m\//i.test(launcherQuery.trim())
    property bool naviSearchUsed: false

    Timer {
        id: naviSearchTimer
        interval: 300
        repeat: false
        onTriggered: rootWindow.naviSearchNow()
    }

    function naviSearchNow() {
        var q = launcherQuery.trim().replace(/^m\//i, "").trim();
        if (!navidrome || q === "") return;
        naviSearchUsed = true;
        navidrome.search(q);
    }

    // Enter right after typing: run the search now instead of using the old results. True = it did that.
    function naviFlush() {
        if (!naviSearchTimer.running) return false;
        naviSearchTimer.stop();
        naviSearchNow();
        return true;
    }

    function naviQuery() { return launcherQuery.trim().replace(/^m\//i, "").trim(); }

    // Music mode shows NO songs at first: a hint while the field is empty, "Loading" while the search runs, then only the results
    function naviResults() {
        var n = navidrome;
        var info = function(key, name, sub) {
            return [{ kind: "navi_empty", key: key, name: name, sub: sub, icon: "audio-x-generic", entry: null, exec: "", rank: 0 }];
        };
        if (!n) return info("navi_none", I18n.tr("Navidrome is not available"), I18n.tr("Turn on Server mode and connect first"));
        var q = naviQuery();
        if (q === "") return info("navi_hint", I18n.tr("Search Navidrome"), I18n.tr("Type the name of a song or an album"));
        if (n.searchFailedQuery === q) return info("navi_failed", I18n.tr("Search failed"), I18n.tr("Check the Navidrome connection"));
        if (n.searchDoneQuery !== q) return info("navi_loading", I18n.tr("Loading…"), I18n.fmt("Searching for \"%1\"", q));
        var it = n.items, out = [];
        for (var i = 0; i < it.length && out.length < 40; i++) {
            var r = it[i], isAlb = r.kind === "album";
            out.push({ kind: isAlb ? "navi_album" : "navi_song", key: "navi_" + i, name: r.title,
                       sub: (isAlb ? I18n.tr("Album") : I18n.tr("Song")) + (r.sub ? "  \u00B7  " + r.sub : "") + "  \u00B7  " + I18n.tr("Enter plays"),
                       icon: isAlb ? "media-optical" : "audio-x-generic", idx: i, entry: null, exec: "", rank: 0 });
        }
        if (out.length === 0) return info("navi_none_found", I18n.tr("No results"), I18n.fmt("Nothing found for \"%1\"", q));
        return out;
    }

    // True while the launcher shows the clipboard history (mode chip says "Clip")
    readonly property bool launcherIsClip: /^(clipboard|clip)(\s|$)/i.test(launcherQuery.trim())

    // Clipboard history rows for the launcher. Newest first, at most clipLauncherCount (Config > Extras).
    // clipHistory / clipLauncherCount are read in here, so the list updates by itself when something new is copied.
    function clipboardResults(filter) {
        var h = clipHistory;
        var out = [];
        for (var i = 0; i < h.length; i++) {
            var t = h[i];
            if (filter !== "" && t.toLowerCase().indexOf(filter) < 0) continue;
            var flat = t.replace(/\s+/g, " ").trim();
            var lines = t.split("\n").length;
            out.push({ kind: "clip", key: "clip_" + i,
                       name: flat.length > 90 ? flat.substring(0, 90) + "\u2026" : flat,
                       sub: (out.length === 0 && filter === "" ? I18n.tr("Latest") + "  \u00B7  " : "") + t.length + " " + I18n.tr("chars") + (lines > 1 ? "  \u00B7  " + lines + " " + I18n.tr("lines") : "") + "  \u00B7  " + I18n.tr("Enter copies"),
                       icon: "edit-paste", entry: null, exec: "", clipText: t, rank: 0 });
            if (out.length >= clipLauncherCount) break;
        }
        if (out.length === 0) {
            out.push({ kind: "clip_empty", key: "clip_empty",
                       name: h.length === 0 ? I18n.tr("Clipboard history is empty") : I18n.tr("No matches"),
                       sub: h.length === 0 ? I18n.tr("Text you copy shows up here") : I18n.tr("Nothing in the history contains that"),
                       icon: "edit-paste", entry: null, exec: "", rank: 0 });
        }
        return out;
    }

    function launchResult(r) {
        if (!r) return;

        // Clipboard history
        if (r.kind === "clip_empty") return;
        if (r.kind === "clip") {
            launcherVisible = false;
            clipSelect(r.clipText);
            return;
        }

        // Music search (play first, then close: closing clears the search, see onLauncherVisibleChanged)
        if (r.kind === "navi_empty") return;
        if (r.kind === "navi_song") { navidrome.openRow(r.idx); launcherVisible = false; return; }
        if (r.kind === "navi_album") { navidrome.playAlbumRow(r.idx); launcherVisible = false; return; }

        // Control center tab
        if (r.kind === "cc_tab") {
            openCcTab(r.tab, r.subTab);
            return;
        }

        // Built-in Config app
        if (r.kind === "config_app") {
            openConfigApp("");
            return;
        }

        // "w/live": open the wallpaper picker with only the Steam workshop wallpapers
        if (r.kind === "wp_live") {
            rootWindow.wpSourceFilter = "Workshop";
            launcherVisible = false;
            if (!wallpaper.getWorkshopFoldersProc.running) wallpaper.getWorkshopFoldersProc.running = true;
            Qt.callLater(function() { rootWindow.wallpaperPickerVisible = true; });
            return;
        }

        // Wallpaper folder selection
        if (r.kind === "wp_dir") {
            if (!r.exec) return;
            
            // r.path = a folder outside ~/wallpapers (e.g. ~/Downloads); otherwise a sub folder of ~/wallpapers
            var targetFolder = r.path ? r.path : Quickshell.env("HOME") + "/wallpapers/" + r.exec;
            rootWindow.wallpaperDir = targetFolder;
            rootWindow.saveSettings();   // remember the folder across config reloads / restarts
            
            if (rootWindow.wallpaper !== undefined) {
                wallpaper.getWorkshopFoldersProc.running = true;
            }
            
            launcherVisible = false;
            rootWindow.pushNotification("Wallpaper", "Folder selected", r.exec + " folder loaded successfully.", false);
            return;
        }

        var c = appUsageCount[r.key] || 0;
        appUsageCount[r.key] = c + 1;
        appUsageCount = appUsageCount;
        var lines = [];
        for (var k in appUsageCount) lines.push(k + "|" + appUsageCount[k]);
        saveUsageProc.data = lines.join("\n");
        saveUsageProc.running = true;
        launcherVisible = false;
        if (r.kind === "app" && r.entry) {
            r.entry.execute();
        } else {
            runProc.cmdText = r.exec;
            Qt.callLater(function() { runProc.running = true; });
        }
    }

    // =====================================================================
    //  [17] CONTROL CENTER TABS
    //       Top tabs and sub tabs (Configuration / Navidrome / Keyboard), page selection,
    //       tab search from the launcher (\) and openCcTab().
    // =====================================================================
    property string ccTab: "main"     // "main" | "sys" | "bt" | "sw" | "server" | "nd" | "phr"

    property string cfgSub: "fx"      // page shown in the Config window: fx | colors | auto | themes | anim | font | wp | widgets

    property bool configVisible: false   // the Config window (section 35) is open

    function openConfigApp(sub) {
        launcherVisible = false;
        powerVisible = false;
        clipVisible = false;
        if (sub !== undefined && sub !== "") cfgSub = sub;
        configVisible = true;
        cfgPageEnter();
    }

    function cfgPageEnter() {
        if (cfgSub === "font") scanFonts();
        if (kbEnabled && (cfgSub === "kbmodes" || cfgSub === "kbcolors")) kbBatPoll();   // aula
        if (cfgSub === "anim") reloadHyprAnim();
    }

    onCfgSubChanged: { if (configVisible) cfgPageEnter(); }

    property string ndSub: "player"   // sub tab shown inside "nd": player | dl (song download)

    readonly property string ccPage: ccTab === "nd" ? (ndSub === "dl" ? "dl" : "nd")
                                   : ccTab

    readonly property bool ccHasSub: ccTab === "nd"

    readonly property var ccSubTabs: ccTab === "nd" ? ndSubTabs : []

    readonly property string ccSubCur: ccTab === "nd" ? ndSub : ""

    function setCcSub(id) {
        if (ccTab === "nd") ndSub = id;
    }

    // Launcher: "\" + part of a tab name lists matching control center tabs
    function ccTabResults(q) {
        var all = [];
        for (var i = 0; i < ccTabsShown.length; i++) {
            var t = ccTabsShown[i];
            all.push({ name: t.label, sub: I18n.tr("Control Center"), tab: t.id, subTab: "", ids: t.id, words: (t.id + " " + t.aliases).toLowerCase() });
        }
        // the Config window (its own app, no longer a control center tab)
        all.push({ name: "Config", label: "Config", sub: I18n.tr("Settings app"), tab: "config", subTab: "", ids: "config", words: "config configuration settings appearance look ayarlar" });
        for (var j = 0; j < cfgSubTabsShown.length; j++) {
            var u = cfgSubTabsShown[j];
            all.push({ name: "Config \u203A " + u.label, label: u.label, sub: I18n.tr("Settings app") + " \u203A " + u.label, tab: "config", subTab: u.id, ids: u.id, words: (u.id + " config configuration " + u.aliases).toLowerCase() });
        }
        for (var n = 0; n < ndSubTabs.length; n++) {
            var nu = ndSubTabs[n];
            all.push({ name: "Navidrome \u203A " + nu.label, label: nu.label, sub: I18n.tr("Control Center") + " \u203A Navidrome", tab: "nd", subTab: nu.id, ids: nu.id, words: (nu.id + " navidrome " + nu.aliases).toLowerCase() });
        }
        var out = [];
        for (var k = 0; k < all.length; k++) {
            var a = all[k];
            var lab = (a.label || a.name).toLowerCase();
            var rank = -1;
            if (q === "") rank = 200 - k;
            else if (lab.indexOf(q) === 0) rank = 100;
            else if (a.ids.indexOf(q) === 0) rank = 90;
            else if (lab.indexOf(q) >= 0) rank = 70;
            else if (a.words.indexOf(q) >= 0) rank = 50;
            if (rank < 0) continue;
            out.push({ kind: "cc_tab", key: "cc_" + a.tab + "_" + a.subTab, name: a.name, sub: a.sub, icon: "preferences-system",
                       entry: null, exec: "", tab: a.tab, subTab: a.subTab, rank: rank - k * 0.01 });
        }
        out.sort(function(x, y) { return y.rank - x.rank; });
        return out;
    }

    function openCcTab(tab, sub) {
        if (tab === "config") { openConfigApp(sub); return; }
        if (tab === "kb") { if (kbEnabled) openConfigApp(sub === "colors" ? "kbcolors" : "kbmodes"); return; }   // the keyboard settings live in Config (only with the keyboard feature on)   // aula
        launcherVisible = false;
        powerVisible = false;
        clipVisible = false;
        notifDetail = null;
        notifDetailFromToast = false;
        if (tab === "dl") { tab = "nd"; sub = "dl"; }       // Song Download now lives under Navidrome
        ccTab = tab;
        if (sub !== undefined && sub !== "") {
            if (tab === "nd") ndSub = sub;
        }
        ccVisible = true;
        updateCcProc.running = true;
    }

    onCcPageChanged: {
        if (ccPage === "font") scanFonts();
        if (ccPage === "anim") reloadHyprAnim();
        if (ccPage === "server") { pollServer(); checkUpdates(); }
        if (ccPage === "bt") bluetooth.refresh();
        if (ccPage === "wifi") { wifi.passFor = ""; wifi.error = ""; wifi.refresh(true); }
        if (ccPage === "nd" && navidrome) navidrome.ensureLoaded();
        // (the System tab shows the output of fetch now, see windows/controlcenter/CcSystemPage.qml: nothing to prepare here)
    }
}
