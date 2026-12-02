import QtQuick
import QtQml
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.data
import qs.modules
import qs.services

// =========================================================================
//  Core.qml - shell state & logic, part 2 of 2 (extends CoreState.qml). shell.qml instantiates this type.
//
//  Parts in this file:
//   Core08AnimationsPanelOpening
//   Core09AnimationsPanelOpeningMore
//   Core10DesktopWidgetPositions
//   Core11ServerMonitorSystem
//   Core12StartupAccentFile
//   Core13WallpaperPickerBackend
//   Core14SmallHelpers
//   Core15ScreenHotPlug
//   Core16UserOptions
//   Core17LockClipboard
// =========================================================================
CoreState {
    id: rootWindow

    // #####################################################################
    // #  PART 08 / Core08AnimationsPanelOpening
    // #    [18] ANIMATIONS, PANEL OPENING, FONT & EFFECTS
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias hyprReloadTimer: hyprReloadTimer
    property alias saveSoon: saveSoon
    property alias hyprAnimProc: hyprAnimProc
    property alias animPreviewTimer: animPreviewTimer

    // the open morph starts when launcherOn turns true; unlock when it is done
    onLauncherOnChanged: {
        if (launcherOn) {
            launcherInputLocked = true;
            launcherUnlockTimer.restart();
        }
    }

    // =====================================================================
    //  [18] ANIMATIONS, PANEL OPENING, FONT & EFFECTS
    //       Animation presets and sliders, sequential open (island first, panel after),
    //       font list and the blur / shadow settings.
    // =====================================================================
    // ---- Animation settings ----
    // animPresetIdx: 0..4 = ready-made preset, -1 = Custom (animCustom, edited with the sliders on the right).
    // Touching any slider while a preset (or Hyprland sync) is active copies its values into Custom and switches to it.
    property int animPresetIdx: 0

    property var animCustom: ({ morph: 250, over: 8, slide: 300, content: 250, dot: 450, ui: 100 })

    // Follow the workspace animation of hyprland.lua (speed, enabled, curve overshoot)
    property bool hyprAnimSync: false

    property bool hyprLoaded: false

    property bool hyprWsEnabled: true

    property real hyprWsSpeed: 4

    property int hyprWsOver10: 0

    property bool hyprWsLinear: false

    property string hyprWsStyle: ""

    property string hyprWsCurve: ""

    readonly property bool hyprActive: hyprAnimSync && hyprLoaded

    readonly property var hyprDerived: {
        var ms = Math.max(0, hyprWsSpeed * 100);        // hyprland speed = deciseconds
        return { morph: Math.round(ms), over: hyprWsOver10, slide: Math.round(ms * 1.2), content: Math.round(ms * 0.85),
                 dot: Math.round(ms * 1.6), ui: Math.max(40, Math.min(250, Math.round(ms / 3))) };
    }

    readonly property var animEff: hyprActive ? hyprDerived
                                   : (animPresetIdx >= 0 && animPresetIdx < animPresets.length ? animPresets[animPresetIdx] : animCustom)

    readonly property bool animEnabled: hyprActive ? hyprWsEnabled : true

    readonly property int animMorphMs: animEff.morph

    readonly property int animOver10: animEff.over

    readonly property int animSlideMs: animEff.slide

    readonly property int animContentMs: animEff.content

    readonly property int animDotMs: animEff.dot

    readonly property int animUiPct: animEff.ui

    readonly property int morphMs: animEnabled ? animMorphMs : 0

    readonly property int slideMs: animEnabled ? animSlideMs : 0

    readonly property int contentMs: animEnabled ? animContentMs : 0

    readonly property int dotMs: animEnabled ? animDotMs : 0

    // Island content choreography (see islandBar "CONTENT CHOREOGRAPHY"). contentMs = the "Content slide-in speed" slider:
    // how long new content takes to glide in; the old content leaves in about half of that (at most 120 ms).
    readonly property int fxInMs: contentMs

    readonly property int fxOutMs: Math.min(ui(120), Math.round(contentMs * 0.5))

    // Default easing: OutBack. Its overshoot is the "Overshoot" setting (animCustom.over / the preset's `over`, in tenths: 8 = 0.8).
    // With overshoot 0 OutBack is exactly OutCubic, so presets with over = 0 look like the old animation.
    // (Capped: a very large overshoot would push a shrinking island below zero size.)
    readonly property real animOvershoot: Math.min(2.5, Math.max(0, animOver10 / 10))

    readonly property int baseEasingType: (hyprActive && hyprWsLinear) ? Easing.Linear : Easing.OutBack

    function ui(ms) { return animEnabled ? Math.round(ms * animUiPct / 100) : 0; }

    readonly property var animPresets: [
        { name: "Default", morph: 250, over: 8,  slide: 300, content: 250, dot: 450, ui: 100 },
        { name: "Soft",    morph: 380, over: 0,  slide: 380, content: 340, dot: 650, ui: 130 },
        { name: "Fast",    morph: 140, over: 0,  slide: 160, content: 140, dot: 260, ui: 60 },
        { name: "Relaxed", morph: 450, over: 22, slide: 380, content: 280, dot: 520, ui: 110 },
        { name: "Sharp",   morph: 200, over: 0,  slide: 220, content: 170, dot: 300, ui: 80 }
    ]

    // the cards shown in the Animation tab: presets + Custom (last)
    readonly property var animCards: animPresets.concat([{ name: "Custom", custom: true, morph: animCustom.morph, over: animCustom.over }])

    function applyAnimPreset(i) {
        hyprAnimSync = false;
        animPresetIdx = i < animPresets.length ? i : -1;
        saveSettings();
    }

    function animCardActive(i) {
        if (hyprActive) return false;
        return i < animPresets.length ? animPresetIdx === i : animPresetIdx === -1;
    }

    function setHyprAnimSync(on) {
        hyprAnimSync = on;
        if (on) reloadHyprAnim();
        saveSettings();
    }

    function animGet(key) { return animEff[key]; }

    function animSet(key, v) {
        var b = animEff;
        var c = { morph: b.morph, over: b.over, slide: b.slide, content: b.content, dot: b.dot, ui: b.ui };
        c[key] = v;
        animCustom = c;
        animPresetIdx = -1;
        hyprAnimSync = false;
        saveSoon.restart();
    }

    function animText(key) {
        var v = animGet(key);
        if (key === "ui") return "%" + v;
        if (key === "over") return (v / 10).toFixed(1);
        return v + " ms";
    }

    function animToString() {
        var c = animCustom;
        return [animPresetIdx, c.morph, c.over, c.slide, c.content, c.dot, c.ui, hyprAnimSync ? 1 : 0].join(",");
    }

    function animFromString(s) {
        var a = s.split(",").map(Number);
        if (a.length < 8) return;
        for (var i = 0; i < 8; i++) if (isNaN(a[i])) return;
        animCustom = { morph: a[1], over: a[2], slide: a[3], content: a[4], dot: a[5], ui: a[6] };
        animPresetIdx = (a[0] >= -1 && a[0] < animPresets.length) ? Math.round(a[0]) : 0;
        hyprAnimSync = a[7] === 1;
    }

    // old "anim=" line (enabled, morph, over, slide, fade, dot, ui, easing, 1): keep what it looked like
    function animFromStringLegacy(s) {
        var a = s.split(",").map(Number);
        if (a.length < 9) return;
        for (var i = 0; i < 9; i++) if (isNaN(a[i])) return;
        if (a[0] !== 1) { animPresetIdx = 0; return; }
        animCustom = { morph: a[1], over: a[2], slide: a[3], content: a[4], dot: a[5], ui: a[6] };
        animPresetIdx = -1;
        for (var p = 0; p < animPresets.length; p++) {
            var q = animPresets[p];
            if (q.morph === a[1] && q.over === a[2] && q.slide === a[3] && q.content === a[4] && q.dot === a[5] && q.ui === a[6]) { animPresetIdx = p; break; }
        }
    }

    // ---- Hyprland (0.55+ Lua config): read the workspace animation out of hyprland.lua ----
    // Reads every *.lua under ~/.config/hypr (symlinks followed, so home-manager / Nix setups work) and looks for
    // hl.animation({ leaf = "workspaces", ... }) and the hl.curve(...) it refers to.
    function reloadHyprAnim() { if (!hyprAnimProc.running) hyprAnimProc.running = true; }

    Process {
        id: hyprAnimProc
        running: true
        command: ["bash", "-c", "d=\"${XDG_CONFIG_HOME:-$HOME/.config}/hypr\"; find -L \"$d\" -name '*.lua' -type f -exec cat {} + 2>/dev/null; true"]
        stdout: StdioCollector { onStreamFinished: rootWindow.parseHyprAnim(this.text) }
    }

    function parseHyprAnim(src) {
        var t = src.replace(/--\[\[[\s\S]*?\]\]/g, "").replace(/--[^\n]*/g, "");
        var anims = {};
        var m;
        var re = /hl\.animation\s*\(\s*\{([\s\S]*?)\}\s*\)/g;
        while ((m = re.exec(t)) !== null) {
            var b = m[1];
            var lf = /leaf\s*=\s*["']([^"']+)["']/.exec(b);
            if (!lf) continue;
            var o = {};
            var en = /enabled\s*=\s*(true|false|1|0)/.exec(b);
            o.enabled = en ? (en[1] === "true" || en[1] === "1") : true;
            var sp = /speed\s*=\s*([\d.]+)/.exec(b);
            if (sp) o.speed = parseFloat(sp[1]);
            var cv = /(?:bezier|curve|spring)\s*=\s*["']([^"']+)["']/.exec(b);
            if (cv) o.curve = cv[1];
            var st = /style\s*=\s*["']([^"']+)["']/.exec(b);
            if (st) o.style = st[1];
            anims[lf[1]] = o;                     // last one wins, like in Hyprland
        }
        var ws = anims.workspaces || anims.workspacesIn || anims.workspacesOut || anims.global;
        if (!ws) { hyprLoaded = false; return; }
        var gl = anims.global || {};

        var curves = {};
        var cr = /hl\.curve\s*\(\s*["']([^"']+)["']\s*,\s*\{([\s\S]*?)\}\s*\)/g;
        while ((m = cr.exec(t)) !== null) {
            var body = m[2];
            if (/type\s*=\s*["']spring["']/.test(body)) {
                var ma = /mass\s*=\s*([\d.]+)/.exec(body);
                var sf = /stiffness\s*=\s*([\d.]+)/.exec(body);
                var dm = /damp\w*\s*=\s*([\d.]+)/.exec(body);
                if (ma && sf && dm) {
                    var zeta = parseFloat(dm[1]) / (2 * Math.sqrt(parseFloat(ma[1]) * parseFloat(sf[1])));
                    curves[m[1]] = { frac: zeta < 1 ? Math.exp(-Math.PI * zeta / Math.sqrt(1 - zeta * zeta)) : 0, linear: false };
                }
            } else {
                var p = /points\s*=\s*\{\s*\{\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\}\s*,\s*\{\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\}/.exec(body);
                if (p) {
                    var x1 = parseFloat(p[1]), y1 = parseFloat(p[2]), x2 = parseFloat(p[3]), y2 = parseFloat(p[4]);
                    curves[m[1]] = { frac: Math.max(0, Math.max(y1, y2) - 1) * 0.75, linear: Math.abs(x1 - y1) < 0.08 && Math.abs(x2 - y2) < 0.08 };
                }
            }
        }

        var name = ws.curve || gl.curve || "";
        var cur = curves[name] || { frac: 0, linear: name === "linear" };
        var enabled = ws.enabled;
        var ga = /animations\s*=\s*\{[^}]*?enabled\s*=\s*(true|false|1|0)/.exec(t);
        if (ga && (ga[1] === "false" || ga[1] === "0")) enabled = false;

        hyprWsEnabled = enabled;
        hyprWsSpeed = ws.speed !== undefined ? ws.speed : (gl.speed !== undefined ? gl.speed : 4);
        hyprWsOver10 = Math.round(Math.min(40, cur.frac * 170));
        hyprWsLinear = cur.linear;
        hyprWsCurve = name;
        hyprWsStyle = ws.style || "";
        hyprLoaded = true;
    }

    // hyprland.lua was reloaded: re-read the animation, and put our window border colors back (the event is handled in section 04)
    Timer {
        id: hyprReloadTimer
        interval: 400
        repeat: false
        onTriggered: { rootWindow.reloadHyprAnim(); rootWindow.applyBorderColor(); }
    }

    // Don't write to disk on every step while dragging the slider
    Timer { id: saveSoon; interval: 500; repeat: false; onTriggered: rootWindow.saveSettings() }

    // Shows the animation: opens the control center, holds it for a moment and closes it again (it never stays open).
    // If it is open already it is closed first. Nothing is waited for needlessly: a closed panel starts right away,
    // and the island's own "pill first" wait is handled by the normal opening logic.
    property bool animPreviewing: false

    property int animPreviewStep: 0

    Timer {
        id: animPreviewTimer
        repeat: false
        onTriggered: {
            if (rootWindow.animPreviewStep === 1) {            // open
                rootWindow.ccVisible = true;
                rootWindow.animPreviewStep = 2;
                interval = rootWindow.morphMs + rootWindow.slideMs + 1000;
                restart();
            } else if (rootWindow.animPreviewStep === 2) {     // close again
                rootWindow.ccVisible = false;
                rootWindow.animPreviewStep = 3;
                interval = rootWindow.morphMs + rootWindow.slideMs + 400;
                restart();
            } else {                                           // done
                rootWindow.animPreviewStep = 0;
                rootWindow.animPreviewing = false;
            }
        }
    }

    function previewAnim() {
        animPreviewTimer.stop();
        animPreviewing = true;
        animPreviewStep = 1;
        ccTab = "main";
        if (ccVisible) {
            ccVisible = false;
            animPreviewTimer.interval = morphMs + slideMs + 250;
        } else {
            animPreviewTimer.interval = 30;
        }
        animPreviewTimer.restart();
    }

    // ---- Sequential open: island appears first, then the panel expands; reversed on close ----
    property bool panelOpen: false      // island is on screen, panel may expand

    property bool panelHold: false      // on close, stays on screen until the island returns to its old size

    readonly property bool needsSlide: autoHideIsland && !islandExpandedByShortcut

    readonly property bool launcherOn: launcherVisible && panelOpen

    readonly property bool ccOn: ccVisible && panelOpen

    readonly property bool powerOn: powerVisible && panelOpen

    // ---- Pill gate ----
    // How far the island has slid in (0 = hidden above the screen, 1 = fully down), highest value of all screens.
    property var pillFracMap: ({})

    property real pillFrac: 0

    function reportPill(name, v) {
        pillFracMap[name] = v;
        updatePillFrac();
    }
    // a monitor was unplugged: its island is gone, so its last value must not hold the others back
    function forgetPill(name) {
        delete pillFracMap[name];
        updatePillFrac();
    }
    function updatePillFrac() {
        // the LOWEST value: an island morphs only when the pill is on screen on every monitor
        var m = 1, any = false;
        for (var k in pillFracMap) { m = Math.min(m, pillFracMap[k]); any = true; }
        if (!any) m = 0;
        if (m !== pillFrac) pillFrac = m;
    }

    // The moment the pill is really there, everything that was waiting for it may open (the timers below are only a safety net)
    onPillFracChanged: {
        if (pillFrac < 0.995) return;
        if (transientWanted && !transientReady) { transientReadyTimer.stop(); transientReady = true; }
        if (islandExpandedByShortcut && !expandReady) { expandReadyTimer.stop(); expandReady = true; }
        if (anyPanel && !panelOpen) { panelOpenTimer.stop(); panelOpen = true; }
    }

    // #####################################################################
    // #  PART 09 / Core09AnimationsPanelOpeningMore
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias panelOpenTimer: panelOpenTimer
    property alias panelHoldTimer: panelHoldTimer
    property alias gsettingsFontProc: gsettingsFontProc
    property alias fontNotifyProc: fontNotifyProc
    property alias gtk3Ini: gtk3Ini
    property alias gtk4Ini: gtk4Ini
    property alias fontScanProc: fontScanProc
    property alias fxSaveTimer: fxSaveTimer

    // Time the pill still needs to be fully on screen: 0 when it already is (cursor on it, fixed mode, desktop without windows,
    // expanded by shortcut, ...). Slow animation presets wait longer, fast ones shorter, an almost finished slide hardly at all.
    function pillWaitMs() {
        if (slideMs <= 0 || pillFrac >= 0.98) return 0;
        // a pill that has not started to move yet still has its 100 ms appearance delay in front of it
        return Math.round((1 - pillFrac) * slideMs) + 20 + (pillFrac <= 0.001 ? 100 : 0);
    }

    Timer {
        id: panelOpenTimer
        interval: 20
        repeat: false
        onTriggered: rootWindow.panelOpen = rootWindow.anyPanel
    }

    Timer {
        id: panelHoldTimer
        interval: morphMs + fxOutMs + 60
        repeat: false
        onTriggered: rootWindow.panelHold = false
    }

    onAnyPanelChanged: {
        if (anyPanel) {
            panelHoldTimer.stop();
            var wasHeld = panelHold;
            panelHold = false;
            var wait = wasHeld ? 0 : pillWaitMs();
            if (wait > 0) { panelOpenTimer.interval = wait + 500; panelOpenTimer.restart(); }
            else { panelOpenTimer.stop(); panelOpen = true; }
        } else {
            panelOpenTimer.stop();
            if (panelOpen) {
                panelOpen = false;
                if (needsSlide) {
                    panelHold = true;
                    panelHoldTimer.restart();
                }
            }
        }
    }

    // ---- Font (Quickshell only; icons stay in a separate font) ----
    // The UI font follows the GTK font setting. Nothing is polled any more: the two settings.ini files are watched
    // (inotify) and `gsettings monitor` only runs when neither file sets a font. A notification is sent when the family changes.
    property string gtkFontRaw: ""

    readonly property string gtkFamily: resolveGtkFont(gtkFontRaw)

    // Config > Font: follow the GTK font (default) or a typed family. A typed name that is not installed falls back to the GTK font.
    property bool fontFollowGtk: true
    property string fontCustom: ""
    readonly property string customFamily: fontFollowGtk ? "" : screenLock.lockFontResolve(fontCustom)
    readonly property string uiFont: customFamily !== "" ? customFamily : (gtkFamily !== "" ? gtkFamily : "JetBrainsMono Nerd Font")

    // "Inter Semi-Bold 11" -> the longest leading part that is an installed family ("Inter")
    function resolveGtkFont(raw) {
        var s = raw.trim().replace(/\s+\d+(\.\d+)?$/, "");
        if (s === "") return "";
        var words = s.split(/\s+/);
        for (var n = words.length; n >= 1; n--) {
            var cand = words.slice(0, n).join(" ").toLowerCase();
            for (var i = 0; i < fontFamilies.length; i++)
                if (fontFamilies[i].toLowerCase() === cand) return fontFamilies[i];
        }
        return words.join(" ");
    }

    property string gtk3IniFont: ""

    property string gtk4IniFont: ""

    property string gsettingsFont: ""

    property bool gtk3Seen: false

    property bool gtk4Seen: false

    readonly property bool gtkIniReady: gtk3Seen && gtk4Seen

    readonly property bool gtkNeedsGsettings: gtkIniReady && gtk3IniFont === "" && gtk4IniFont === ""

    onGtkNeedsGsettingsChanged: { if (gtkNeedsGsettings && !gsettingsFontProc.running) gsettingsFontProc.running = true; }

    function iniFontOf(txt) {
        var m = /^gtk-font-name\s*=\s*(.+)$/m.exec(txt || "");
        return m ? m[1].trim() : "";
    }

    // gtk-3.0 wins over gtk-4.0, then gsettings (same order as before)
    function applyGtkFont() {
        if (!gtkIniReady) return;
        var v = gtk3IniFont !== "" ? gtk3IniFont : (gtk4IniFont !== "" ? gtk4IniFont : gsettingsFont);
        if (v === "" || v === gtkFontRaw) return;
        var hadFont = gtkFontRaw !== "";
        var oldFamily = resolveGtkFont(gtkFontRaw);
        var newFamily = resolveGtkFont(v);
        gtkFontRaw = v;
        // not for the very first value (startup) and not when only the size changed
        if (hadFont && newFamily !== oldFamily) fontNotifyProc.show(newFamily);
    }

    onGtk3IniFontChanged: applyGtkFont()

    onGtk4IniFontChanged: applyGtkFont()

    onGsettingsFontChanged: applyGtkFont()

    onGtkIniReadyChanged: applyGtkFont()

    FileView {
        id: gtk3Ini
        path: Quickshell.env("HOME") + "/.config/gtk-3.0/settings.ini"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { rootWindow.gtk3IniFont = rootWindow.iniFontOf(text()); rootWindow.gtk3Seen = true; }
        onLoadFailed: { rootWindow.gtk3IniFont = ""; rootWindow.gtk3Seen = true; }
    }

    FileView {
        id: gtk4Ini
        path: Quickshell.env("HOME") + "/.config/gtk-4.0/settings.ini"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { rootWindow.gtk4IniFont = rootWindow.iniFontOf(text()); rootWindow.gtk4Seen = true; }
        onLoadFailed: { rootWindow.gtk4IniFont = ""; rootWindow.gtk4Seen = true; }
    }

    // gsettings fallback (only used while neither settings.ini sets a font)
    Process {
        id: gsettingsFontProc
        command: ["gsettings", "get", "org.gnome.desktop.interface", "font-name"]
        stdout: StdioCollector {
            onStreamFinished: rootWindow.gsettingsFont = this.text.trim().replace(/^'|'$/g, "")
        }
    }

    Process {
        id: gsettingsMonitorProc
        running: rootWindow.gtkNeedsGsettings
        command: ["gsettings", "monitor", "org.gnome.desktop.interface", "font-name"]
        stdout: SplitParser {
            onRead: (line) => { if (!gsettingsFontProc.running) gsettingsFontProc.running = true; }
        }
    }

    // "Font changed" notification (arguments are passed as an array: no shell, so odd font names are safe)
    Process {
        id: fontNotifyProc
        property string family: ""
        command: family === "" ? [] : ["notify-send", "-a", "Quickshell", "-i", "preferences-desktop-font", Data.fontChangedTitle, Data.fontChangedBody(family)]
        function show(f) { family = f; running = false; running = true; }
    }

    Timer { running: true; interval: 300; repeat: false; onTriggered: rootWindow.scanFonts() }

    readonly property string iconFont: "JetBrainsMono Nerd Font"

    property var fontFamilies: []

    property bool fontsLoaded: false

    property string fontQuery: ""

    Process {
        id: fontScanProc
        // "fc-list : family" prints every family name of each face ("Name1,Name2"); the old command only kept the first one.
        // two listings (all family names / first family of every face); both are merged with Qt's own list below
        command: ["bash", "-c", "{ fc-list : family; fc-list -f '%{family[0]}\\n'; } 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                var seen = {};
                var arr = [];
                function add(n) {
                    n = n.trim();
                    if (n === "" || n.charAt(0) === ".") return;
                    var k = n.toLowerCase();
                    if (seen[k]) return;
                    seen[k] = true;
                    arr.push(n);
                }
                var lines = this.text.split("\n");
                for (var i = 0; i < lines.length; i++) {
                    // names are separated by "," but a comma inside a name is written as "\,"
                    var cur = "";
                    var ln = lines[i];
                    for (var k = 0; k < ln.length; k++) {
                        var ch = ln.charAt(k);
                        if (ch === "\\" && k + 1 < ln.length) { cur += ln.charAt(k + 1); k++; }
                        else if (ch === ",") { add(cur); cur = ""; }
                        else cur += ch;
                    }
                    add(cur);
                }
                // Qt's own list = exactly the fonts this UI can render
                if (typeof Qt.fontFamilies === "function") {
                    var qf = Qt.fontFamilies();
                    for (var q = 0; q < qf.length; q++) add(qf[q]);
                }
                arr.sort(function(a, b) { var x = a.toLowerCase(), y = b.toLowerCase(); return x < y ? -1 : (x > y ? 1 : 0); });
                rootWindow.fontFamilies = arr;
                rootWindow.fontsLoaded = true;
            }
        }
    }

    function scanFonts() {
        if (!fontScanProc.running) fontScanProc.running = true;   // rescan every time the tab opens (new fonts show up without a restart)
    }

    readonly property var shownFonts: {
        var q = fontQuery.trim().toLowerCase();
        if (q === "") return fontFamilies;
        return fontFamilies.filter(function(f) { return f.toLowerCase().indexOf(q) >= 0; });
    }

    function fxGet(k) {
        switch (k) {
        case "glass": return glassOpacity;
        case "shlevel": return shadowLevel;
        case "shsize": return shadowSize;
        case "bglight": return bgLight;
        case "bgtint": return bgTint;
        case "fsize": return fontSizePct;
        case "fspace": return fontSpacing10;
        case "pillw": return pillWidth;
        case "pillh": return pillHeight;
        case "trackms": return trackAnimMs;
        case "lockmin": return screenLock.lockMinutes;
        case "lockspeed": return screenLock.lockAnimPct;
        case "wpspeed": return wallpaper.wpSpeedPct;
        case "lockblur": return screenLock.lockBlur;
        case "lockglow": return screenLock.lockGlow;
        case "fetchsize": return fetch.fetchSizePct;
        case "fetchwsize": return fetch.fetchWidgetSizePct;
        case "lockfetchsize": return fetch.lockFetchSizePct;
        case "clipcount": return clipLauncherCount;
        }
        return 0;
    }

    function fxSet(k, v) {
        switch (k) {
        case "glass": glassOpacity = v; break;
        case "shlevel": shadowLevel = v; break;
        case "shsize": shadowSize = v; break;
        case "bglight": bgLight = v; applyWallpaperColors(); break;
        case "bgtint": bgTint = v; applyWallpaperColors(); break;
        case "fsize": fontSizePct = v; break;
        case "fspace": fontSpacing10 = v; break;
        case "pillw": pillWidth = v; break;
        case "pillh": pillHeight = v; break;
        case "trackms": trackAnimMs = v; break;
        case "lockmin": screenLock.lockMinutes = v; break;
        case "lockspeed": screenLock.lockAnimPct = v; break;
        case "wpspeed": wallpaper.wpSpeedPct = v; break;
        case "lockblur": screenLock.lockBlur = v; break;
        case "lockglow": screenLock.lockGlow = v; break;
        case "fetchsize": fetch.fetchSizePct = v; break;
        case "fetchwsize": fetch.fetchWidgetSizePct = v; break;
        case "lockfetchsize": fetch.lockFetchSizePct = v; break;
        case "clipcount": clipLauncherCount = v; break;
        }
        fxSaveTimer.restart();
    }

    function fxText(k) {
        switch (k) {
        case "glass": return glassOpacity + "%";
        case "shlevel": return shadowLevel + "%";
        case "shsize": return shadowSize + " px";
        case "bglight": return bgLight + "%";
        case "bgtint": return bgTint + "%";
        case "fsize": return fontSizePct + "%";
        case "fspace": return (fontSpacing10 / 10).toFixed(1) + " px";
        case "pillw": return pillWidth + " px";
        case "pillh": return pillHeight + " px";
        case "trackms": return trackAnimMs + " ms";
        case "lockmin": return screenLock.lockMinutes + (screenLock.lockMinutes === 1 ? " minute" : " minutes");
        case "lockspeed": return "%" + screenLock.lockAnimPct;
        case "wpspeed": return "%" + wallpaper.wpSpeedPct;
        case "lockblur": return screenLock.lockBlur === 0 ? "off" : screenLock.lockBlur + "%";
        case "lockglow": return screenLock.lockGlow === 0 ? "off" : screenLock.lockGlow + "%";
        case "fetchsize": return fetch.fetchSizePct + "%";
        case "fetchwsize": return fetch.fetchWidgetSizePct + "%";
        case "lockfetchsize": return fetch.lockFetchSizePct + "%";
        case "clipcount": return String(clipLauncherCount);
        }
        return "";
    }

    function fxActive(k) {
        if (k === "glass") return blurEnabled;
        if (k === "shlevel" || k === "shsize") return shadowEnabled;
        if (k === "bglight" || k === "bgtint") return bgAuto;
        if (k === "lockmin") return screenLock.lockEnabled;
        if (k === "wpspeed") return !wallpaper.wpFollowAnim;
        if (k === "lockfetchsize") return fetch.lockFetchOn;
        return true;
    }

    // Alpha of shadow ring i (0 = next to the island); the falloff shape is the same for every size
    // One 1 px ring per pixel of shadow size (8..40 rings) so the gradient has no visible bands
    readonly property int shadowRings: Math.max(8, Math.min(40, Math.round(shadowSize)))

    // Shadow profile: t = 0 at the island edge, 1 at the outer end of the shadow. A wide soft falloff plus a tight
    // contact core, faded to exactly 0 at the end, so there is no visible cut-off line.
    function shadowTarget(t) {
        if (t >= 1) return 0;
        var wide = Math.exp(-2.2 * t * t);
        var tight = Math.exp(-16 * t * t);
        var s = Math.max(0, Math.min(1, (t - 0.45) / 0.55));
        var win = 1 - s * s * (3 - 2 * s);
        return 0.5 * shadowLevel / 100 * (0.62 * wide + 0.38 * tight) * win;
    }

    // The rings are stacked (ring i covers everything from the island edge out to (i + 1) steps), so there are no seams
    // between neighbouring rings. A ring's own alpha is what is still missing between the target of its band and the
    // target of the next band further out.
    function shadowAlpha(i) {
        var tHere = shadowTarget((i + 0.5) / shadowRings);
        var tNext = (i + 1 < shadowRings) ? shadowTarget((i + 1.5) / shadowRings) : 0;
        return Math.max(0, Math.min(0.95, 1 - (1 - tHere) / (1 - tNext)));
    }

    Timer { id: fxSaveTimer; interval: 400; repeat: false; onTriggered: rootWindow.saveSettings() }   // save once dragging stops

    // =====================================================================
    //  [19] LAUNCHER EXTRAS
    //       "> command" runs a shell command, "kill/ name" force-kills a program.
    // =====================================================================

    // ---- "> command": run a shell command; if it finishes within ~1.5 s its output is shown as a toast ----
    function runLauncherCmd(c) {
        c = (c || "").trim();
        if (c === "") return;
        if (cmdRunProc.running) { pushNotification("Command", "Busy", "The previous command is still starting", false); return; }
        cmdRunProc.cmd = c;
        Qt.callLater(function() { cmdRunProc.running = true; });
    }

    // #####################################################################
    // #  PART 10 / Core10DesktopWidgetPositions
    // #    [20] DESKTOP WIDGET POSITIONS
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias cmdRunProc: cmdRunProc
    property alias killProc: killProc

    Process {
        id: cmdRunProc
        property string cmd: ""
        environment: ({ "QS_CMD": cmd })
        command: cmd === "" ? [] : ["bash", "-c", rootWindow.cmdRunScript]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = this.text.trim();
                if (out !== "") rootWindow.pushNotification("Command", "> " + cmdRunProc.cmd, out, false);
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
        command: target === "" ? [] : ["bash", "-c", rootWindow.killScript]
        stdout: StdioCollector {
            onStreamFinished: {
                var r = this.text.trim();
                var n = killProc.target;
                if (r === "killall" || r === "pkill") rootWindow.pushNotification("Kill", "Killed " + n, "SIGKILL sent (" + r + " -9)", false);
                else if (r === "none") rootWindow.pushNotification("Kill", "Nothing to kill", "No process matches \"" + n + "\"", false);
                else if (r === "short") rootWindow.pushNotification("Kill", "Name too short", "Use at least 2 characters", false);
            }
        }
    }

    // =====================================================================
    //  [20] DESKTOP WIDGET POSITIONS
    //       Per-widget offset, temporary move mode and show / hide state (Configuration > Widgets).
    // =====================================================================
    // ---- Desktop widgets: offset from the screen center + temporary "movable" edit mode ----
    // Movable is NOT saved: after a restart every widget is fixed again (movable = temporary full-screen window).
    property var widgetCfg: ({
        day:   { dx: 0, dy: -188, movable: false },
        clock: { dx: 0, dy: 0,    movable: false }
    })

    // true while any of the CPU / RAM / GPU desktop widgets is shown (keeps the statistics polling alive)
    readonly property bool sysWidgetsOn: !widgetHidden("cpu") || !widgetHidden("ram") || !widgetHidden("gpu")

    function wcfg(id) {
        var c = widgetCfg[id];
        if (c) return c;
        var d = widgetDefaults[id] || { dx: 0, dy: 0 };
        return { dx: d.dx, dy: d.dy, movable: false };
    }

    function _wclone() {
        var o = {};
        for (var k in widgetCfg) o[k] = widgetCfg[k];
        return o;
    }

    function setWidgetPos(id, dx, dy, persist) {
        var o = _wclone();
        var c = wcfg(id);
        o[id] = { dx: dx, dy: dy, movable: c.movable };
        widgetCfg = o;
        if (persist) saveSettings();
    }

    function setWidgetMovable(id, on) {
        var o = _wclone();
        var c = wcfg(id);
        o[id] = { dx: c.dx, dy: c.dy, movable: on };
        widgetCfg = o;
    }

    function resetWidget(id) {
        var d = widgetDefaults[id] || { dx: 0, dy: 0 };
        setWidgetPos(id, d.dx, d.dy, true);
    }

    // Widgets hidden from the desktop (toggle in Configuration > Widgets, or right click > Hide)
    // (the fetch widget is hidden until it is switched on in Configuration > Widgets: "fetchseen" marks that the user has been through
    //  this, so a settings file from before the widget existed does not suddenly show it)
    property var hiddenWidgets: ({ fetch: true, fetchseen: true })

    // The widget windows are created only for widgets that are not hidden (a hidden DesktopWidget still keeps its window, its bindings and its
    // timers alive). The window itself hides at once (DesktopWidget.visible); the object is destroyed a moment later, never inside the click
    // handler that hid it. Start value = the default hidden set; the settings file updates it right after it is read.
    property var hiddenWidgetsLive: ({ fetch: true, fetchseen: true })
    onHiddenWidgetsChanged: hiddenLiveTimer.restart()
    Timer { id: hiddenLiveTimer; interval: 60; repeat: false; onTriggered: rootWindow.hiddenWidgetsLive = rootWindow.hiddenWidgets }
    function widgetKept(id) {
        if (id === "music" && !serverMode) return false;
        return hiddenWidgetsLive[id] !== true;
    }

    function widgetHidden(id) {
        if (id === "music" && !serverMode) return true;        // the Navidrome widget only exists in server mode
        return hiddenWidgets[id] === true;
    }

    function setWidgetHidden(id, on) {
        var o = {};
        for (var k in hiddenWidgets) o[k] = hiddenWidgets[k];
        if (on) o[id] = true; else delete o[id];
        hiddenWidgets = o;
        saveSettings();
    }

    function hiddenToString() {
        var a = [];
        for (var k in hiddenWidgets) if (hiddenWidgets[k]) a.push(k);
        return a.join(",");
    }

    function hiddenFromString(v) {
        var o = {};
        var p = v.split(",");
        for (var i = 0; i < p.length; i++) if (p[i] !== "") o[p[i]] = true;
        if (!o.fetchseen) { o.fetch = true; o.fetchseen = true; }
        hiddenWidgets = o;
    }

    function widgetsToString() {
        var parts = [];
        for (var k in widgetCfg) parts.push(k + ":" + Math.round(widgetCfg[k].dx) + ":" + Math.round(widgetCfg[k].dy));
        return parts.join(",");
    }

    function widgetsFromString(s) {
        var o = _wclone();
        var items = s.split(",");
        for (var i = 0; i < items.length; i++) {
            var p = items[i].split(":");
            if (p.length < 3) continue;
            var dx = parseInt(p[1]);
            var dy = parseInt(p[2]);
            if (isNaN(dx) || isNaN(dy)) continue;
            o[p[0]] = { dx: dx, dy: dy, movable: false };
        }
        widgetCfg = o;
    }

    // #####################################################################
    // #  PART 11 / Core11ServerMonitorSystem
    // #    [21] SERVER MONITOR & SYSTEM UPDATES
    // #    [22] CPU MOOD, NOTIFICATION DETAIL & DESKTOP DOTS
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias updCheckProc: updCheckProc
    property alias updRunProc: updRunProc
    property alias wsModel: wsModel
    property alias wsCleanupTimer: wsCleanupTimer

    // =====================================================================
    //  [21] SERVER MONITOR & SYSTEM UPDATES
    //       ssh + podman watcher for the Server tab (with a grace period for restarting containers)
    //       and the pacman update check / run.
    // =====================================================================
    // ---- Server monitor (Server tab + background watcher) ----
    // srvTarget = ssh target of the machine that runs podman: "user@host", an ssh alias, or "local" for this PC.
    // Empty = monitoring off. Key-based ssh is required (BatchMode, no password prompts).
    property string srvTarget: ""

    readonly property string srvHost: { var t = srvTarget.trim(); var i = t.lastIndexOf("@"); return i >= 0 ? t.substring(i + 1) : t; }

    property string srvState: "unknown"      // unknown | up | down

    property string srvPing: ""

    property int srvTemp: -1                 // server CPU temperature in °C (-1 = unknown)

    property int srvLoad: -1                 // server load in % (1 min loadavg / cores)

    readonly property int srvMoodLevel: (srvTemp >= 85 || srvLoad >= 70) ? 2 : ((srvLoad >= 35 || srvTemp >= 75) ? 1 : 0)

    property bool srvPodmanOk: false         // we have a baseline container list

    property string srvError: ""

    property string srvRaw: ""               // raw `podman ps -a` output (or the ssh/podman error text)

    readonly property bool srvShowList: srvState === "up" && srvError === "" && srvContainers.length > 0

    readonly property string srvRawDisplay: srvTarget.trim() === "" ? I18n.tr("Set the ssh target in Config > Connections (or \"local\")")
        : (srvState === "down" ? I18n.tr("Server is offline")
        : (srvError !== "" ? srvRaw : (srvPodmanOk ? I18n.tr("No containers") : I18n.tr("Checking..."))))

    property var srvContainers: []

    property bool srvPrimed: false           // first poll only sets the baseline (no notifications)

    property int srvUpdates: -1              // -1 checking, -2 checkupdates missing, -3 check failed

    readonly property int srvRunning: { var n = 0; for (var i = 0; i < srvContainers.length; i++) if (srvContainers[i].state === "running") n++; return n; }

    // The watcher itself (ssh / podman polling, notifications) is modules/ModServerMonitor.qml: it only exists while Server mode is on.
    Instantiator {
        id: srvModule
        active: rootWindow.serverMode
        model: 1
        delegate: ModServerMonitor { host: rootWindow }
    }

    function pollServer() { if (srvModule.object) srvModule.object.poll(); }

    function setSrvTarget(t) {
        srvTarget = t.trim();
        srvState = "unknown"; srvPing = ""; srvError = ""; srvRaw = ""; srvContainers = []; srvPodmanOk = false; srvPrimed = false;
        if (srvModule.object) srvModule.object.resetTracking();
        saveSettings();
        pollServer();
    }

    // ---- pacman updates ----
    Process {
        id: updCheckProc
        environment: ({ "SRV_TARGET": rootWindow.srvTarget.trim() })
        command: ["bash", "-c", rootWindow.updCheckScript]
        stdout: StdioCollector {
            onStreamFinished: {
                var v = this.text.trim();
                var n = parseInt(v);
                rootWindow.srvUpdates = (v === "NA") ? -2 : (isNaN(n) ? -3 : n);
                if (rootWindow.updAfterCheck) {
                    rootWindow.updAfterCheck = false;
                    var tt = rootWindow.srvTarget.trim();
                    if (rootWindow.srvUpdates === 0)
                        rootWindow.pushNotification("Pacman", "No updates available", ((tt === "" || tt === "local") ? "this machine" : tt) + " is already up to date", false);
                    else
                        rootWindow.startSystemUpdate();   // pending, or the check itself was impossible: just try the update
                }
            }
        }
    }

    function checkUpdates() {
        srvUpdates = -1;
        if (!updCheckProc.running) updCheckProc.running = true;
    }

    property bool updAfterCheck: false   // "Update now" was pressed: check first, run only if something is pending

    // Runs `sudo -n pacman -Syu --noconfirm` in the background ON THE SERVER over ssh (or locally if the target
    // is "local"): no terminal, no password prompt. Needs passwordless sudo for pacman on that machine.
    // When it finishes the script sends notify-send ("System updated" / "Update failed").
    Process {
        id: updRunProc
        environment: ({ "SRV_TARGET": rootWindow.srvTarget.trim() })
        command: ["bash", "-c", rootWindow.updRunScript]
        onRunningChanged: { if (!running) rootWindow.checkUpdates(); }
    }

    function runSystemUpdate() {
        if (updRunProc.running || updCheckProc.running) return;
        updAfterCheck = true;
        checkUpdates();
    }

    function startSystemUpdate() {
        if (updRunProc.running) return;
        var t = srvTarget.trim();
        pushNotification("Pacman", "Update started", ((t === "" || t === "local") ? "this machine" : t) + ": pacman -Syu running in the background", false);
        updRunProc.running = true;
    }

    // =====================================================================
    //  [22] CPU MOOD, NOTIFICATION DETAIL & DESKTOP DOTS
    //       Smoothed CPU face, the notification detail view and the workspace dots that fade in / out.
    // =====================================================================
    // ---- Notification detail ----
    property var notifDetail: null

    // true => detail was opened by clicking the notification toast (popup); in that case
    // closing the detail closes the panel entirely instead of falling back to control center.
    property bool notifDetailFromToast: false

    function openNotifDetail(item) {
        notifDetail = item;
        notifDetailFromToast = true;
        launcherVisible = false;
        powerVisible = false;
        ccTab = "main";
        ccVisible = true;
    }

    // Close the notification detail: if opened from the toast, close the whole panel;
    // if opened from inside control center (notification list), only close the detail.
    function closeNotifDetail() {
        notifDetail = null;
        if (notifDetailFromToast) {
            notifDetailFromToast = false;
            ccVisible = false;
        }
    }

    // ---- Desktop dots: a vanished workspace's dot slowly fades, a new one grows in ----
    ListModel { id: wsModel }

    Timer {
        id: wsCleanupTimer
        interval: dotMs + 80
        repeat: false
        onTriggered: {
            for (var i = wsModel.count - 1; i >= 0; i--)
                if (!wsModel.get(i).alive) wsModel.remove(i);
        }
    }

    function syncWorkspaces() {
        var ids = workspaceIds;
        var anyDead = false;
        for (var i = 0; i < wsModel.count; i++) {
            var al = ids.indexOf(wsModel.get(i).wsId) >= 0;
            if (wsModel.get(i).alive !== al) wsModel.setProperty(i, "alive", al);
            if (!al) anyDead = true;
        }
        for (var j = 0; j < ids.length; j++) {
            var found = false;
            for (var k = 0; k < wsModel.count; k++) {
                if (wsModel.get(k).wsId === ids[j]) { found = true; break; }
            }
            if (!found) {
                var pos = 0;
                while (pos < wsModel.count && wsModel.get(pos).wsId < ids[j]) pos++;
                wsModel.insert(pos, { wsId: ids[j], alive: true });
            }
        }
        if (anyDead) wsCleanupTimer.restart();
    }

    onWorkspaceIdsChanged: syncWorkspaces()

    Timer { running: true; interval: 400; repeat: false; onTriggered: rootWindow.syncWorkspaces() }

    // #####################################################################
    // #  PART 12 / Core12StartupAccentFile
    // #    [23] STARTUP, ACCENT FILE & APP WATCHERS
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias accentFile: accentFile
    property alias appListProc: appListProc
    property alias saveUsageProc: saveUsageProc
    property alias accentReloadTimer: accentReloadTimer

    // =====================================================================
    //  [23] STARTUP, ACCENT FILE & APP WATCHERS
    //       Reads the last wallpaper, watches the wallpaper accent file, app usage counts,
    //       app / pipe watchers and the trigger-file poll.
    // =====================================================================
    // On startup: the last selected image is read from the "qs_wallpaper_current" file;
    // it is written to currentWallpaper so that card starts selected in the picker.
    Process {
        id: initSystemProc
        running: true
        command: ["bash", "-c",
            "target=$(head -n1 \"$HOME/.cache/qs_wallpaper_current\" 2>/dev/null);" +
            "[ -n \"$target\" ] && [ -e \"$target\" ] || exit 0;" +
            "if [ -d \"$target\" ]; then printf 'DIR:%s\\n' \"$target\"; else printf '%s\\n' \"$target\"; fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = this.text.trim();
                if (out !== "") {
                    var first = out.split("\n")[0];
                    if (first.indexOf("DIR:") === 0) {
                        // a workshop folder: the wallpaper app restores and draws it itself
                        currentWallpaper = first.substring(4);
                    } else {
                        currentWallpaper = first;
                        wallpaperImage = currentWallpaper;
                        if (wallpaper.isVideoPath(first)) wallpaper.awwwStopLater(4000); else wallpaper.awwwSet(currentWallpaper, true);
                    }
                }
            }
        }
    }

    // Theme color is computed when the picker applies an image (applyWallpaperProc) and
    // written to ~/.cache/qs_theme_accent; when the file changes, themeAccent is updated.
    property string lastAccentHex: ""

    Timer { id: accentReloadTimer; interval: 250; repeat: false; onTriggered: accentFile.reload() }

    FileView {
        id: accentFile
        path: Quickshell.env("HOME") + "/.cache/qs_theme_accent"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            var c = text().trim();
            if (!settingsLoaded || !/^#[0-9A-Fa-f]{6}$/.test(c)) return;
            lastAccentHex = c.toLowerCase();
            wpColor = c.toLowerCase();
            rootWindow.applyWallpaperColors();
        }
    }

    Process {
        id: loadUsageProc
        running: true
        command: ["bash", "-c", "cat $HOME/.cache/qs_app_usage 2>/dev/null || echo ''"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.trim().split("\n");
                var obj = {};
                for (var i = 0; i < lines.length; i++) {
                    var parts = lines[i].split("|");
                    if (parts.length === 2) obj[parts[0]] = parseInt(parts[1]) || 0;
                }
                appUsageCount = obj;
            }
        }
    }

    Process {
        id: saveUsageProc
        property string data: ""
        command: ["bash", "-c", "printf '%s' \"$USAGE_DATA\" > \"$HOME/.cache/qs_app_usage\""]
        environment: ({"USAGE_DATA": data})
    }

    Process {
        id: appListProc
        command: ["bash", "-c", "
            declare -A seen

            # 1. Scan only the Flatpak application directories
            flatpak_dirs=(
                \"/var/lib/flatpak/exports/share/applications\"
                \"$HOME/.local/share/flatpak/exports/share/applications\"
            )

            for d in \"${flatpak_dirs[@]}\"; do
                [ -d \"$d\" ] || continue
                for f in \"$d\"/*.desktop; do
                    [ -f \"$f\" ] || continue
                    filename=\"${f##*/}\"; filename=\"${filename%.desktop}\"
                    [ -n \"${seen[$filename]}\" ] && continue

                    name=$(grep -m1 '^Name=' \"$f\" | cut -d= -f2-)
                    exec=$(grep -m1 '^Exec=' \"$f\" | cut -d= -f2- | sed 's/ *%[uUfFdDnNickvm]//g' | tr -d '\\n')
                    nodisplay=$(grep -m1 '^NoDisplay=' \"$f\" | cut -d= -f2- | tr -d '[:space:]')

                    [ \"$nodisplay\" = \"true\" ] && continue
                    [ -z \"$name\" ] || [ -z \"$exec\" ] && continue

                    seen[\"$filename\"]=1
                    
                    # Extract the executable binary name and record it to avoid duplicates
                    read -r first_word _ <<< \"$exec\"
                    exec_base=$(basename \"$first_word\" | sed 's/\\\"//g' | tr -d \"'\")
                    seen[\"$exec_base\"]=1

                    printf '%s\\t%s\\t%s\\t%s\\n' \"$filename\" \"$name\" \"$exec\" \"\"
                done
            done 2>/dev/null

            # 2. Scan only the binaries under /usr/bin
            if [ -d \"/usr/bin\" ]; then
                for f in /usr/bin/*; do
                    [ -x \"$f\" ] && [ -f \"$f\" ] || continue
                    bin_name=\"${f##*/}\"

                    # Skip hidden files and ones already added via flatpak
                    [[ \"$bin_name\" =~ ^\\. ]] && continue
                    [ -n \"${seen[$bin_name]}\" ] && continue

                    seen[\"$bin_name\"]=1
                    printf '%s\\t%s\\t%s\\t%s\\n' \"$bin_name\" \"$bin_name\" \"$bin_name\" \"\"
                done
            fi
        "]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.trim().split("\n");
                var arr = [];
                for (var i = 0; i < lines.length; i++) {
                    if (!lines[i].includes("\t")) continue;
                    var parts = lines[i].split("\t");
                    if (parts.length >= 4) {
                        arr.push({ filename: parts[0], name: parts[1], exec: parts[2], icon: parts[3] });
                    }
                }
                appList = arr;
                appListScanMs = Date.now();
            }
        }
    }

    Process {
        id: appWatcherProc
        running: true
        command: ["bash", "-c", "inotifywait -m -e create,delete,moved_to,moved_from /usr/share/applications /usr/bin /usr/local/bin $HOME/.local/share/applications 2>/dev/null | while read -r line; do echo 'REFRESH'; done"]
        stdout: SplitParser {
            onRead: (line) => {
                if (line.trim() === "REFRESH") appRefreshDebounce.restart();
            }
        }
    }

    Process {
        id: pipeWatcherProc
        running: true
        command: ["bash", "-c", "tail -f /tmp/quickshell_pipe 2>/dev/null"]
        stdout: SplitParser {
            onRead: (line) => {
                console.log("Trigger received over pipe, refreshing list...")
                appListProc.running = true
            }
        }
    }

    // ---- Wallpaper backend: services/WallpaperService.qml ----
    readonly property alias wallpaper: wallpaperService
    WallpaperService { id: wallpaperService; host: rootWindow }

    // #####################################################################
    // #  PART 14 / Core14SmallHelpers
    // #    [25] SMALL HELPERS
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias volumeProc: volumeProc
    property alias logoutProc: logoutProc
    property alias runProc: runProc
    property alias clipCopyProc: clipCopyProc
    property alias dirProc: dirProc
    property alias webProc: webProc
    property alias openFileProc: openFileProc

    // =====================================================================
    //  [25] SMALL HELPERS
    //       Folder listing, open file, logout, web search and the PulseAudio volume event monitor.
    // =====================================================================
    Process {
        id: dirProc
        property string targetPath: "/"
        command: ["bash", "-c", "ls -1p -- \"$TARGET_PATH\" 2>/dev/null"]
        environment: ({"TARGET_PATH": targetPath})
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.trim().split("\n");
                var arr = [];
                for (var i = 0; i < lines.length; i++) {
                    if (lines[i] !== "") arr.push(lines[i]);
                }
                launcherItems = arr;
            }
        }
    }

    Process {
        id: runProc
        property string cmdText: ""
        command: cmdText !== "" ? ["bash", "-c", "setsid sh -c \"$CMD\" >/dev/null 2>&1 &"] : []
        environment: ({ "CMD": cmdText })
    }

    Process {
        id: openFileProc
        property string filePath: ""
        command: ["bash", "-c",
            "[ -e \"$FILE_PATH\" ] || exit 0;" +
            "if [ -x \"$FILE_PATH\" ] && file \"$FILE_PATH\" | grep -qE 'ELF|shell script|executable'; then" +
            "  \"$FILE_PATH\" >/dev/null 2>&1 &;" +
            "else" +
            "  xdg-open \"$FILE_PATH\" >/dev/null 2>&1 &;" +
            "fi"
        ]
        environment: ({"FILE_PATH": filePath})
    }

    Process {
        id: logoutProc
        command: ["bash", "-c", "hyprshutdown >/dev/null 2>&1 || hyprctl dispatch 'hl.dsp.exit'"]
    }

    Process {
        id: webProc
        property string queryText: ""
        command: ["bash", "-c",
            "encoded=$(python3 -c \"import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1]))\" \"$QUERY\" 2>/dev/null);" +
            "[ -n \"$encoded\" ] && [ -n \"$SEARCH_URL\" ] && xdg-open \"${SEARCH_URL}${encoded}\" >/dev/null 2>&1 &"
        ]
        environment: ({"QUERY": queryText, "SEARCH_URL": rootWindow.searchUrl})
    }

    Process {
        id: musicTrackProc
        running: true
        // status, title, artist, cover (separated by U+2016, which no title contains): the island shows them when Server mode is off
        command: ["bash", "-c", "playerctl -F metadata --format '{{status}}\u2016{{title}}\u2016{{artist}}\u2016{{mpris:artUrl}}' 2>/dev/null"]
        stdout: SplitParser {
            onRead: (line) => {
                var p = line.split("\u2016");
                var title = p.length >= 2 ? p[1].trim() : "";
                mediaStatus = p.length >= 2 ? p[0].trim() : "";
                if (title !== mprisTitle && mprisTitle !== "" && title !== "") { trackDir = 1; trackChangeSeq++; }   // the island's song change animation
                mprisTitle = title;
                mprisArtist = p.length >= 3 ? p[2].trim() : "";
                mprisArt = p.length >= 4 ? p[3].trim() : "";
                currentTrackText = (title !== "") ? title : I18n.tr("No track playing");
            }
        }
    }

    Process {
        id: volumeProc
        running: true
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = this.text.trim();
                var m = raw.match(/Volume:\s*([\d.]+)/);
                if (m) {
                    var pct = Math.round(parseFloat(m[1]) * 100);
                    currentVolumeText = "%" + pct;
                    var vNow = Math.min(100, pct);
                    var mNow = raw.indexOf("[MUTED]") >= 0;
                    var skip = rootWindow.sliderDragging || volumeApplyTimer.running || volumeSetProc.running;
                    if (!skip) {
                        var changed = volInit && (vNow !== volumeValue || mNow !== volumeMuted);
                        volumeValue = vNow;
                        volumeMuted = mNow;
                        if (changed) showOsdFor("volume");
                    }
                    volInit = true;
                }
            }
        }
    }

    Process {
        id: volumeMonitorProc
        running: true
        command: ["bash", "-c", "pactl subscribe 2>/dev/null | grep --line-buffered -E \"on (sink|server)( |$)\""]
        stdout: SplitParser {
            onRead: (line) => {
                volumeDebounce.restart();
            }
        }
    }

    // Next / previous song. The island's player is the built-in Navidrome object (the island's right click calls navidrome.next()),
    // not an MPRIS player, so it is controlled directly; any other MPRIS player is only used when Navidrome is not playing.
    function musicStep(dir) {
        var n = navidrome;
        trackDirHint = dir > 0 ? 1 : -1;          // tells the song change animation which way to move
        if (n && n.active) {
            var names = dir > 0 ? ["next"] : ["prev", "previous", "prevTrack", "previousTrack", "back"];
            for (var i = 0; i < names.length; i++) {
                if (typeof n[names[i]] === "function") { n[names[i]](); return; }
            }
            console.warn("musicStep: Navidrome has no previous-track function (tried " + names.join(", ") + ")");
            return;
        }
        runAction(mediaCmd(dir > 0 ? "next" : "previous"), true);
    }

    // Next / previous ALBUM (built-in Navidrome player only: it follows the album list the song was started from).
    function musicAlbumStep(dir) {
        var n = navidrome;
        if (!n || !n.active) return;
        trackDirHint = dir > 0 ? 1 : -1;
        if (dir > 0) n.nextAlbum(); else n.prevAlbum();
    }

    // Music commands for the FIFOs (/tmp/qs_fifo and, while the screen is locked, /tmp/qs_lock_fifo):
    //     MEDIA_PAUSE    pause the song (the built-in Navidrome player AND every other MPRIS player)
    //     MEDIA_PLAY     play again (the Navidrome player when it has a song, else the player that playerctl finds)
    //     MEDIA_TOGGLE   playing -> pause, paused -> play (aliases: MEDIA_PLAYPAUSE, PLAYPAUSE, PLAY_PAUSE, MEDIA)
    //     MEDIA_STOP     stop: Navidrome is paused (it has no stop), the other players are stopped
    //     MEDIA_NEXT / MEDIA_PREV   next / previous song (handled in the listener below: musicStep)
    //     MEDIA_NEXT_ALBUM / MEDIA_PREV_ALBUM   next / previous album (Navidrome player only: musicAlbumStep)
    // Returns true when the command was a music command.
    function mediaFifo(cmd) {
        var n = navidrome, nd = (n && n.active);
        if (cmd === "MEDIA_PAUSE" || cmd === "PAUSE") {
            if (nd && n.playing) n.togglePause();
            runAction("playerctl -a pause", true);
        } else if (cmd === "MEDIA_STOP" || cmd === "STOP") {
            if (nd && n.playing) n.togglePause();
            runAction("playerctl -a stop", true);
        } else if (cmd === "MEDIA_PLAY") {
            if (nd) { if (n.paused) n.togglePause(); }
            else runAction("playerctl play", true);
        } else if (cmd === "MEDIA_TOGGLE" || cmd === "MEDIA_PLAYPAUSE" || cmd === "PLAYPAUSE" || cmd === "PLAY_PAUSE" || cmd === "MEDIA") {
            if (nd) n.togglePause();
            else runAction("playerctl play-pause", true);
        } else if (cmd === "MEDIA_NEXT") { musicStep(1); }
        else if (cmd === "MEDIA_PREV") { musicStep(-1); }
        else if (cmd === "MEDIA_NEXT_ALBUM") { musicAlbumStep(1); }
        else if (cmd === "MEDIA_PREV_ALBUM") { musicAlbumStep(-1); }
        else return false;
        return true;
    }

    Process {
        id: commandListenerProc
        running: true
        command: ["bash", "-c", "rm -f /tmp/qs_fifo; mkfifo /tmp/qs_fifo; stdbuf -oL tail -f /tmp/qs_fifo"]
        stdout: SplitParser {
            onRead: (line) => {
                var cmd = line.trim();
                // music keys work everywhere, also while the screen is locked
                if (mediaFifo(cmd)) return;
                // lock screen up (or about to come up): every command is dropped, except LOCK: the same command that locked unlocks again
                // (a keybind on "echo LOCK > /tmp/qs_fifo" works as a toggle). The lock screen also has its own FIFO: /tmp/qs_lock_fifo
                if (screenLock.lockBlocksInput) { if ((cmd === "LOCK" || cmd === "SCREENSAVER") && screenLock.lockActive) screenLock.lockStop(); return; }
                if (fullscreenActive && (cmd === "TOGGLE_LAUNCHER" || cmd === "TOGGLE_CC" || cmd === "TOGGLE_POWER" || cmd === "TOGGLE_WP" || cmd === "TOGGLE_ISLAND" || cmd === "TOGGLE_NAVI_SEARCH")) return;
                if (cmd === "TOGGLE_LAUNCHER" || cmd === "TOGGLE_CC" || cmd === "TOGGLE_POWER" || cmd === "TOGGLE_WP") clipVisible = false;
                if (cmd === "TOGGLE_LAUNCHER") {
                    launcherVisible = !launcherVisible;
                    if (launcherVisible) {
                        if (Date.now() - appListScanMs > 60000) appListProc.running = true;
                        ccVisible = false;
                        powerVisible = false;
                    }
                    // (the launcher clears its own input when it closes: IslandWindow.qml > IslandLauncher onVisibleChanged)
                }
                else if (cmd === "TOGGLE_CC") {
                    ccVisible = !ccVisible;
                    powerVisible = false;
                    launcherVisible = false;
                    if (ccVisible) updateCcProc.running = true;
                }
                else if (cmd === "TOGGLE_POWER") {
                    powerVisible = !powerVisible;
                    ccVisible = false;
                    launcherVisible = false;
                }
                else if (cmd === "TOGGLE_WP") {
                    wallpaperPickerVisible = !wallpaperPickerVisible;
                    if (wallpaperPickerVisible) wallpaper.getWorkshopFoldersProc.running = true;
                }
                else if (cmd === "TOGGLE_ISLAND") {
                    if (ccVisible || launcherVisible || powerVisible) {
                        // another panel is open: switch to the expanded layout (it used to be toggled behind the panel and only showed up later)
                        ccVisible = false; launcherVisible = false; powerVisible = false;
                        islandExpandedByShortcut = true;
                    } else {
                        islandExpandedByShortcut = !islandExpandedByShortcut;
                    }
                }
                else if (cmd === "TOGGLE_NAVI_SEARCH") {
                    // echo TOGGLE_NAVI_SEARCH > /tmp/qs_fifo : the launcher in the pill opens in music mode ("m/" is typed for you).
                    // The same command again closes it.
                    if (navidrome) {
                        if (launcherVisible && launcherIsNavi) launcherVisible = false;
                        else {
                            clipVisible = false; ccVisible = false; powerVisible = false;
                            launcherPrefill = "m/";
                            if (!launcherVisible) {
                                launcherVisible = true;
                                if (Date.now() - appListScanMs > 60000) appListProc.running = true;
                            }
                            navidrome.ensureLoaded();
                        }
                    }
                }
                else if (cmd === "MEM_TRIM") { if (typeof gc === "function") gc(); }   // echo MEM_TRIM > /tmp/qs_fifo : free unused JS memory now
                else if (cmd === "ISLAND_MODE") { cycleIslandMode(); }          // Fixed -> Auto-hide -> Hidden -> Fixed
                else if (cmd === "TOGGLE_REC") { recorder.toggle(); }
                else if (cmd === "LOCK" || cmd === "SCREENSAVER") { screenLock.lockStart(); }            // echo LOCK > /tmp/qs_fifo   (hypridle lock_cmd, keybind, ...)
                else if (cmd === "UNLOCK") { screenLock.lockStop(); }
                else if (cmd === "VOL_UP") { changeVolume(5); }
                else if (cmd === "VOL_DOWN") { changeVolume(-5); }
                else if (cmd === "VOL_MUTE") { toggleMute(); }
                else if (cmd === "BRIGHT_UP") { changeBrightness(5); }
                else if (cmd === "BRIGHT_DOWN") { changeBrightness(-5); }
                // (music commands: mediaFifo() above)
            }
        }
    }

    // =====================================================================
    //  [26] CLIPBOARD, BLUETOOTH, RECORDER, CAVA & STOPWATCH
    //       Backends for the clipboard picker, Bluetooth tab, screen recorder, audio visualizer and timer tab.
    // =====================================================================

    // Nerd Font glyph from a code point (keeps this block free of raw private-use characters)
    function glyph(cp) {
        var c = cp - 0x10000;
        return String.fromCharCode(0xD800 + (c >> 10), 0xDC00 + (c & 0x3FF));
    }

    // ---- Clipboard history ----
    // `wl-paste --watch` collects every text copy (RAM only, newest first, last clipMax items).
    // Own FIFO, separate from /tmp/qs_fifo:
    //     echo TOGGLE_CLIP > /tmp/qs_clip_fifo      open / close the picker
    //     echo CLEAR_CLIP  > /tmp/qs_clip_fifo      wipe the history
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
            ccVisible = false;
            powerVisible = false;
            launcherVisible = false;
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
                try { rootWindow.clipAdd(JSON.parse(line)); } catch (e) {}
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
        command: ["bash", "-c", "rm -f /tmp/qs_clip_fifo; mkfifo /tmp/qs_clip_fifo; stdbuf -oL tail -f /tmp/qs_clip_fifo"]
        stdout: SplitParser {
            onRead: (line) => {
                var cmd = line.trim();
                if (rootWindow.screenLock.lockBlocksInput) return;          // lock screen up: the clipboard FIFO is ignored too
                if (cmd === "TOGGLE_CLIP") { if (!rootWindow.fullscreenActive) rootWindow.toggleClip(); }
                else if (cmd === "CLEAR_CLIP") rootWindow.clipHistory = [];
            }
        }
    }

    // ---- Bluetooth, Wi-Fi, screen recorder: each owns its state and processes (Services.qml) ----
    readonly property alias bluetooth: bluetoothService
    readonly property alias wifi: wifiService
    readonly property alias recorder: recorderService
    readonly property alias cava: cavaService
    readonly property alias stopwatch: stopwatchService
    BluetoothService { id: bluetoothService; host: rootWindow }
    WifiService { id: wifiService; host: rootWindow }
    RecorderService { id: recorderService; host: rootWindow }
    CavaService { id: cavaService; host: rootWindow }
    StopwatchService { id: stopwatchService; host: rootWindow }

    // #####################################################################
    // #  PART 15 / Core15ScreenHotPlug
    // #    [27] SCREEN HOT-PLUG
    // #    [32] NAVIDROME PLAYER
    // #    [33] SONG DOWNLOAD
    // #####################################################################
    // ids of objects in this file that other files refer to by name
    property alias screenRebuildTimer: screenRebuildTimer
    property alias wpPrevClear: wpPrevClear

    // #####################################################################
    // ##
    // ##  PART 2 - WINDOWS
    // ##  Everything that is drawn on screen: wallpaper, pickers, the island, desktop widgets.
    // ##
    // #####################################################################

    // Frees the old wallpaper texture once the new one has fully faded in
    Timer { id: wpPrevClear; interval: 200; repeat: false; onTriggered: rootWindow.wallpaperPrev = "" }

    // =====================================================================
    //  [27] SCREEN HOT-PLUG
    //       Rebuilds the layer-shell windows when a monitor is unplugged / plugged back in.
    // =====================================================================
    // When a monitor is unplugged / plugged back in, the layer-shell windows of the wallpaper and the
    // desktop widgets can end up on a dead output. Instead of trusting Quickshell.screens directly, these
    // windows use screenModel: on every change it is emptied (all old windows are destroyed) and refilled
    // after a short delay (the compositor needs a moment to settle), so fresh windows are created.
    property var screenModel: Quickshell.screens

    Connections {
        target: Quickshell
        function onScreensChanged() {
            rootWindow.screenModel = [];
            screenRebuildTimer.restart();
        }
    }

    Timer {
        id: screenRebuildTimer
        interval: 900
        repeat: false
        onTriggered: rootWindow.screenModel = Quickshell.screens
    }

    // =====================================================================
    //  [32] NAVIDROME PLAYER
    //       Playback backend; the tab UI is windows/controlcenter/NavidromeTab.qml.
    // =====================================================================
    // Server / user / password live at the top of modules/Navidrome.qml
    // Created ONLY while Server mode is on (Config > Connections); with it off `navidrome` / `songDl` are null and nothing of them runs.
    // Everything that reads them checks for null (the tabs and the desktop widget are created only together with them).
    Instantiator {
        id: navidromeModule
        active: rootWindow.serverMode
        model: 1
        delegate: Navidrome {}
    }
    readonly property var navidrome: navidromeModule.object
    onNavidromeChanged: { if (navidrome) applyNavidromeServer(); }

    // =====================================================================
    //  [33] SONG DOWNLOAD
    //       Download backend; the tab UI is windows/controlcenter/SongDownloadTab.qml.
    // =====================================================================
    // Server address lives at the top of modules/SongDownload.qml (talks to app.py)
    Instantiator {
        id: songDlModule
        active: rootWindow.serverMode
        model: 1
        delegate: SongDownload { library: rootWindow.navidrome }
    }
    readonly property var songDl: songDlModule.object
    onSongDlChanged: { if (songDl) applyNavidromeServer(); }

    // #####################################################################
    // #  PART 16 / Core16UserOptions
    // #    [36] ISLAND OPTIONS   pill size (Config > Island), song change animation, connection addresses (Config > Connections)
    // #####################################################################
    // =====================================================================
    //  [36] ISLAND OPTIONS
    //       All of these are saved in ~/.config/qs-shell/config (see CoreState.qml > Core03SettingsFile) and edited in the Config window.
    // =====================================================================
    // ---- main pill size (the small idle pill) ----
    property int pillWidth: 100          // 60 .. 260
    property int pillHeight: 34          // 26 .. 64

    // ---- song change animation (expanded layout + the desktop music widget) ----
    property int trackAnimMs: 420        // duration in ms, 150 .. 1200
    property bool trackAnimFade: true    // fade in / out while sliding
    property int trackDir: 1             // direction of the LAST change: +1 = next (moves right), -1 = previous (moves left)
    property int trackChangeSeq: 0       // +1 on every song change: views start their animation when this changes
    property int trackDirHint: 0         // set by "next" / "previous" actions right before they run (0 = unknown)
    property var trackHistory: []

    readonly property string trackKeyNow: (navidrome && navidrome.active) ? (navidrome.current.title + "|" + navidrome.current.artist) : ""
    onTrackKeyNowChanged: {
        if (trackKeyNow === "") return;
        trackDir = trackDirectionFor(trackKeyNow);
        trackChangeSeq++;
    }

    // Direction of a song change: an explicit hint (fifo / click) wins; otherwise going back to the song that was playing
    // before the current one counts as "previous", everything else (also the end of a song) as "next".
    function trackDirectionFor(key) {
        var d = trackDirHint;
        trackDirHint = 0;
        var h = trackHistory;
        var back = h.length >= 2 && h[h.length - 2] === key;
        if (d === 0) d = back ? -1 : 1;
        if (d < 0 && back) h.pop(); else h.push(key);
        if (h.length > 30) h.shift();
        trackHistory = h;
        return d;
    }

    // Config > Island: play the animation once without changing the song
    function previewTrackAnim(dir) { trackDir = dir; trackChangeSeq++; }

    // ---- connection addresses (Config > Connections) ----
    // Server mode (Config > Connections), OFF by default: the Navidrome client, its tab, the desktop player widget, the Server tab and the
    // server monitoring only exist when it is on. Off = the island shows what any MPRIS player plays (playerctl).
    property bool serverMode: false
    // Navidrome server address, user and password (Config > Connections)
    property string navidromeServer: ""
    property string navidromeUser: ""
    property string navidromePass: ""
    // address of the song download service (app.py on the server), used by the Navidrome tab
    property string songDlServer: ""
    // Web search ("?" in the launcher): the query is appended to this address
    property string searchUrl: "https://duckduckgo.com/?q="

    // what the island plays (Server mode off): the player that playerctl follows, see musicTrackProc in Core.qml > Core14SmallHelpers
    property string mprisTitle: ""
    property string mprisArtist: ""
    property string mprisArt: ""

    // Interface language: auto (follows the system locale) | en | tr   (Config > General). The texts live in I18n.qml / I18n.qml > I18nTr.
    property string langChoice: "auto"
    onLangChoiceChanged: I18n.choice = langChoice

    // Optional control center tabs (Config > General): Bluetooth is on by default, Wi-Fi is off by default
    property bool showBtTab: true
    property bool showWifiTab: false

    // control center tabs: Navidrome and Server only in server mode; Wi-Fi and Bluetooth only while their switch is on
    readonly property var ccTabsShown: {
        var out = [];
        for (var i = 0; i < ccTopTabs.length; i++) {
            var id = ccTopTabs[i].id;
            if (!serverMode && (id === "nd" || id === "server")) continue;
            if (id === "bt" && !showBtTab) continue;
            if (id === "wifi" && !showWifiTab) continue;
            out.push(ccTopTabs[i]);
        }
        return out;
    }
    onShowBtTabChanged: { if (!showBtTab && ccTab === "bt") ccTab = "main"; }
    onShowWifiTabChanged: { if (!showWifiTab && ccTab === "wifi") ccTab = "main"; }
    // Config pages: the two keyboard pages only when the keyboard feature (Config > Extras) is on   // aula-or: // Config pages shown in the sidebar
    readonly property var cfgSubTabsShown: {
        var out = [];
        for (var i = 0; i < cfgSubTabs.length; i++) {
            var id = cfgSubTabs[i].id;
            if (!kbEnabled && (id === "kbmodes" || id === "kbcolors")) continue;   // aula
            out.push(cfgSubTabs[i]);
        }
        return out;
    }
    onServerModeChanged: { if (!serverMode && (ccTab === "nd" || ccTab === "server")) ccTab = "main"; }

    function applyNavidromeServer() {
        var s = navidromeServer.trim();
        // both objects only exist while Server mode is on; they are applied again as soon as they are created (Core.qml > Core15ScreenHotPlug)
        if (navidrome) {
            var changed = navidrome.server !== s || navidrome.user !== navidromeUser || navidrome.password !== navidromePass;
            navidrome.server = s;
            navidrome.user = navidromeUser;
            navidrome.password = navidromePass;
            if (changed && typeof navidrome.reload === "function") navidrome.reload();
        }
        if (songDl) songDl.server = songDlServer.trim();
    }
    onNavidromeServerChanged: { if (settingsLoaded) applyNavidromeServer(); }
    onNavidromeUserChanged: { if (settingsLoaded) applyNavidromeServer(); }
    onNavidromePassChanged: { if (settingsLoaded) applyNavidromeServer(); }
    onSongDlServerChanged: { if (settingsLoaded) applyNavidromeServer(); }
    onSettingsLoadedChanged: { if (settingsLoaded) applyNavidromeServer(); }

    function connValue(which) {
        if (which === "navidrome") return navidromeServer;
        if (which === "navuser") return navidromeUser;
        if (which === "navpass") return navidromePass;
        if (which === "songdl") return songDlServer;
        return which === "search" ? searchUrl : srvTarget;
    }

    function setConnectionOption(which, value) {
        if (which === "navidrome") navidromeServer = value.trim();
        else if (which === "navuser") navidromeUser = value.trim();
        else if (which === "navpass") navidromePass = value.replace(/[\r\n]/g, "");
        else if (which === "songdl") songDlServer = value.trim();
        else if (which === "search") searchUrl = value.trim();
        else if (which === "ssh") { setSrvTarget(value); return; }
        saveSettings();
    }

    // #####################################################################
    // #  PART 17 / Core17LockClipboard
    // #    [37] MATUGEN PALETTE   scheme type, the palette written by matugen (~/.cache/qs_matugen.json)
    // #    [38] LOCK SCREEN       own lock screen (no hyprlock): idle timer, empty workspace, lock / unlock
    // #    [39] CLIPBOARD LIST    how many entries the launcher shows for "clipboard"
    // #####################################################################
    // =====================================================================
    //  [37] MATUGEN PALETTE
    //       The wallpaper colors come from matugen now (Data.wpColorScript, run by applyWallpaperProc).
    //       The accent is matugen's "primary"; the whole palette is kept in matugenColors for everything that wants more
    //       than one color (lock screen shimmer, Config > Extras preview).
    // =====================================================================
    // matugen --type value: scheme-tonal-spot | scheme-vibrant | scheme-expressive | scheme-content | scheme-fidelity |
    //                       scheme-fruit-salad | scheme-rainbow | scheme-neutral | scheme-monochrome | scheme-smart
    property string matugenScheme: "scheme-tonal-spot"

    // Also render the templates of ~/.config/matugen/config.toml (only if that file exists)
    property bool matugenTemplates: true

    // Flat palette of the current wallpaper: { primary: "#a9c7ff", on_primary: ..., surface: ..., ... }
    property var matugenColors: ({})

    function mgColor(name, fallback) {
        var v = matugenColors[name];
        return (typeof v === "string" && /^#[0-9A-Fa-f]{6}$/.test(v)) ? v : fallback;
    }

    FileView {
        id: matugenFile
        path: Quickshell.env("HOME") + "/.cache/qs_matugen.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var j = JSON.parse(text());
                if (j && typeof j === "object") rootWindow.matugenColors = j;
            } catch (e) {}
        }
    }

    // Runs matugen again on the wallpaper that is shown right now (after the scheme type or the template option changed)
    function rerunMatugen() {
        var p = wallpaperImage !== "" ? wallpaperImage : currentWallpaper;
        if (p === "" || p.charAt(0) !== "/") return;
        wallpaper.applyWallpaperProc.running = false;
        wallpaper.applyWallpaperProc.targetFolder = p;
        wallpaper.applyWallpaperProc.running = true;
    }

    function setMatugenScheme(id) {
        if (id === matugenScheme) return;
        matugenScheme = id;
        saveSettings();
        rerunMatugen();
    }

    function setMatugenTemplates(on) {
        matugenTemplates = on;
        saveSettings();
        if (on) rerunMatugen();
    }

    // ---- Screensaver lock and the fetch logo: services/LockService.qml, services/FetchService.qml ----
    readonly property alias screenLock: lockService
    readonly property alias fetch: fetchService
    LockService { id: lockService; host: rootWindow }
    FetchService { id: fetchService; host: rootWindow }

    // ---- Missing program warnings: services/DepsService.qml ----
    readonly property alias deps: depsService
    DepsService { id: depsService; host: rootWindow }

    // The control center item (a MouseArea) that has the KEYBOARD focus, or null (set by windows/controlcenter/CcKeyboard.qml; the tabs use it to draw a ring)
    property var ccFocusItem: null

    // =====================================================================
    //  [39] CLIPBOARD LIST
    //       Type "clipboard" in the launcher: the newest clipLauncherCount copied texts (history itself: Core.qml > Core14SmallHelpers,
    //       it keeps up to clipMax entries). Config > Extras.
    // =====================================================================
    property int clipLauncherCount: 8        // 1 .. 30 (never more than clipMax)

    function clearClipHistory() { clipHistory = []; }

    // #####################################################################
    // #  PART 18 / memory housekeeping
    // #    Qt frees JS garbage lazily, so after a long session (lots of browsing, hours of music) the shell keeps hundreds of MB it no longer uses.
    // #    This runs the garbage collector a few seconds after a panel (launcher, control center,
    // #    config ...) closes, which is when the big lists and pages have just been dropped (no repeating timer: nothing runs while the shell is idle).
    // #    `echo MEM_TRIM > /tmp/qs_fifo` does it on demand.
    // #####################################################################
    function memTrim() {
        if (anyMenuVisible || configVisible || wallpaperPickerVisible || screenLock.lockActive || screenLock.lockUiUp) return;
        if (typeof gc === "function") gc();
    }
    Timer { id: memTrimSoon; interval: 6000; repeat: false; onTriggered: rootWindow.memTrim() }
    Connections {
        target: rootWindow
        function onAnyMenuVisibleChanged() { if (!rootWindow.anyMenuVisible) memTrimSoon.restart(); }
        function onConfigVisibleChanged() { if (!rootWindow.configVisible) memTrimSoon.restart(); }
        function onWallpaperPickerVisibleChanged() { if (!rootWindow.wallpaperPickerVisible) memTrimSoon.restart(); }
    }
}
