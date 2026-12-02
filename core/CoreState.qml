import QtQuick
import QtQml
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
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
//  Parts in this file:
//   CoreConstants
//   Core01ThemeTokens
//   Core02KittyColorSync
//   Core03SettingsFile
//   Core04LiveStatus
//   Core05LiveStatusMore
//   Core06ControlCenterBackends
//   Core07Launcher
//
//  Optional engines (modules/) are created from here with an Instantiator, only while their switch is on.
// =========================================================================
Scope {

    // #####################################################################
    // #  PART 00 / CoreConstants
    // #####################################################################
    id: rootWindow

    // ---- constants that live in Data.qml > Scripts / Data.qml > Presets / Data.qml > Strings (kept as root properties, so rootWindow.<name> / host.<name> still work) ----
    readonly property var _dayNames: Data._dayNames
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
    readonly property var widgetDefaults: Data.widgetDefaults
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
    readonly property alias launcher: launcherService
    LauncherService { id: launcherService; host: rootWindow }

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
            clipboard.clipVisible = false; wallpaperPickerVisible = false; islandExpandedByShortcut = false;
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
            if (rootWindow.hyprWindowEvents[n]) rootWindow.winTrack.winPoke();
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

    property bool settingsLoaded: false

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

    property bool anyMenuVisible: ccVisible || powerVisible || launcherVisible || clipboard.clipVisible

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
        command: ["bash", Data.script("kitty-colors.sh")]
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
            rootWindow.backlight.initBrightness();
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

    readonly property alias winTrack: winTrackService
    WindowService { id: winTrackService; host: rootWindow }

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
            phraseBook.pickPhrase();   // a new random phrase every time the control center opens
        }
    }

    // #####################################################################
    // #  PART 06 / Core06ControlCenterBackends
    // #    [15] CONTROL CENTER BACKENDS
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias appRefreshDebounce: appRefreshDebounce

    // =====================================================================
    //  [15] CONTROL CENTER BACKENDS
    //       Phrases tab data, volume control, quick-setting tiles (Wi-Fi, Bluetooth, night light ...) and power menu entries.
    // =====================================================================
    // ---- Volume ----
    readonly property alias volume: volumeService
    VolumeService { id: volumeService; host: rootWindow }

    // App list: /usr/bin change events arrive in bursts; merge them and scan once
    property real appListScanMs: 0

    Timer { id: appRefreshDebounce; interval: 1500; repeat: false; onTriggered: appListProc.running = true }

    readonly property alias tiles: tilesService
    TileService { id: tilesService; host: rootWindow }

    // #####################################################################
    // #  PART 07 / Core07Launcher
    // #    [16] LAUNCHER
    // #    [17] CONTROL CENTER TABS
    // #####################################################################
    // ids of objects in this file that other files refer to by name

    // =====================================================================
    //  [16] LAUNCHER
    //       Query handling, app list with usage ordering and result ranking (matchScore).
    // =====================================================================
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
        clipboard.clipVisible = false;
        if (sub !== undefined && sub !== "") cfgSub = sub;
        configVisible = true;
        cfgPageEnter();
    }

    function cfgPageEnter() {
        if (cfgSub === "font") fonts.scanFonts();
        if (kbEnabled && (cfgSub === "kbmodes" || cfgSub === "kbcolors")) kbBatPoll();   // aula
        if (cfgSub === "anim") hyprAnim.reloadHyprAnim();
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
        clipboard.clipVisible = false;
        notifDetail = null;
        notifDetailFromToast = false;
        if (tab === "dl") { tab = "nd"; sub = "dl"; }       // Song Download now lives under Navidrome
        ccTab = tab;
        if (sub !== undefined && sub !== "") {
            if (tab === "nd") ndSub = sub;
        }
        ccVisible = true;
        backlight.updateCcProc.running = true;
    }

    onCcPageChanged: {
        if (ccPage === "font") fonts.scanFonts();
        if (ccPage === "anim") hyprAnim.reloadHyprAnim();
        if (ccPage === "server") { server.pollServer(); server.checkUpdates(); }
        if (ccPage === "bt") bluetooth.refresh();
        if (ccPage === "wifi") { wifi.passFor = ""; wifi.error = ""; wifi.refresh(true); }
        if (ccPage === "nd" && navidrome) navidrome.ensureLoaded();
        // (the System tab shows the output of fetch now, see windows/controlcenter/CcSystemPage.qml: nothing to prepare here)
    }
}
