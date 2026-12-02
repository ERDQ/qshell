import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// FontService - follows the GTK font setting, resolves a typed family, lists the installed fonts.
// One instance, rootWindow.fonts.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- Font (Quickshell only; icons stay in a separate font) ----
    // The UI font follows the GTK font setting. Nothing is polled any more: the two settings.ini files are watched
    // (inotify) and `gsettings monitor` only runs when neither file sets a font. A notification is sent when the family changes.
    property string gtkFontRaw: ""

    readonly property string gtkFamily: resolveGtkFont(gtkFontRaw)

    // Config > Font: follow the GTK font (default) or a typed family. A typed name that is not installed falls back to the GTK font.
    property bool fontFollowGtk: true
    property string fontCustom: ""
    readonly property string customFamily: fontFollowGtk ? "" : mod.host.screenLock.lockFontResolve(fontCustom)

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
        onLoaded: { mod.gtk3IniFont = mod.iniFontOf(text()); mod.gtk3Seen = true; }
        onLoadFailed: { mod.gtk3IniFont = ""; mod.gtk3Seen = true; }
    }

    FileView {
        id: gtk4Ini
        path: Quickshell.env("HOME") + "/.config/gtk-4.0/settings.ini"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { mod.gtk4IniFont = mod.iniFontOf(text()); mod.gtk4Seen = true; }
        onLoadFailed: { mod.gtk4IniFont = ""; mod.gtk4Seen = true; }
    }

    // gsettings fallback (only used while neither settings.ini sets a font)
    Process {
        id: gsettingsFontProc
        command: ["gsettings", "get", "org.gnome.desktop.interface", "font-name"]
        stdout: StdioCollector {
            onStreamFinished: mod.gsettingsFont = this.text.trim().replace(/^'|'$/g, "")
        }
    }

    Process {
        id: gsettingsMonitorProc
        running: mod.gtkNeedsGsettings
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

    Timer { running: true; interval: 300; repeat: false; onTriggered: mod.scanFonts() }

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
                mod.fontFamilies = arr;
                mod.fontsLoaded = true;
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
}
