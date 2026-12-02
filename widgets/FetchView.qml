import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// FetchView - shows the output of "fetch" (https://github.com/areofyl/fetch): the distro logo as a spinning 3D relief    (was FetchView.qml)
// (and, unless noInfo, the system info next to it). Used by the control center's fetch tab (windows/controlcenter/CcSystemPage.qml) and by the lock screen
// (Overlays.qml > LockScreen, logo only).
//
// How it works: fetch is a terminal program, so it runs inside a pseudo terminal (`script`, from util-linux; the window size is set with
// stty to the size of this item). Its output is a stream of frames, each one starts with ESC[H (cursor home). Every frame is turned into
// styled text (ANSI colours -> theme colours) and shown in a monospace Text. With `interactive`, dragging the mouse rotates the logo (fetch
// understands SGR mouse events; they are sent to its stdin). It only runs while `run` is true.
// Stopping: a single "q" byte makes fetch quit by itself (SIGTERM would leave it running behind `script`).
// ---------------------------------------------------------------------
Item {
    id: fv
    required property var rootWindow

    // ---- what to show ----
    property string fetchBin: ""           // absolute path of the fetch binary
    property bool run: false               // start / stop
    property bool noInfo: false            // logo only (fetch --no-info)
    property bool interactive: true        // drag = rotate
    property bool showHint: true           // "drag to rotate"
    property color fgColor: rootWindow.themeFg      // the default text colour (and, unless logoColor is set, the logo)
    property color logoColor: fgColor               // fetch's white = the logo (Config > Extras: colour of the fetch logos)
    property bool recolorLogo: false                // true: the WHOLE logo is drawn in logoColor (fetch's own colours are replaced)
    property real sizeMul: 1.0             // logo size multiplier (Config), 1.0 = automatic size
    // how fetch shades the 3D relief (fetch --shading-mode): "default" = no flag (fetch's own config / ascii), "ascii" (.,-~:;=!*#$@),
    // "blocks" (2x2 sub cells) or "sextants" (2x3 sub cells; needs a font with the Symbols for Legacy Computing glyphs)
    property string shadeMode: "default"
    // frame rate cap: fetch draws 20 frames a second and every frame costs a parse + a text layout here. 0 = every frame, otherwise at most this many
    property int maxFps: 0
    property double lastFrameMs: 0
    property string lastRaw: ""           // the last raw frame (identical frames are skipped)
    readonly property string shadeFlag: (shadeMode === "ascii" || shadeMode === "blocks" || shadeMode === "sextants") ? shadeMode : ""
    property real baseSize: -1             // -1 = automatic (from the number of rows), else fetch's --size before sizeMul
    property int fontPx: 10
    property real cellH: 12
    property int forceCols: 0              // 0 = as many as fit into the width
    property int forceRows: 0              // 0 = as many as fit into the height
    property string monoFamily: rootWindow.iconFont          // JetBrainsMono Nerd Font

    // ---- state ----
    // mirrorOf: show the frames of ANOTHER FetchView instead of running an own process (the lock screen shows the desktop widget's
    // fetch while it moves from the widget to its place: one process, so the logo keeps turning and never starts again)
    property var mirrorOf: null
    readonly property string shownMarkup: mirrorOf ? mirrorOf.frameMarkup : frameMarkup
    readonly property bool gotFrame: shownMarkup !== ""
    property bool failed: false            // it keeps stopping right after it starts
    property string frameMarkup: ""
    property real startedAt: 0
    property int quickExits: 0

    // ---- terminal grid (cell = one monospace character) ----
    // measured with the SAME kind of text that is shown (styled text, &nbsp;), see the probe below
    readonly property real cellW: probe.contentWidth > 20 ? probe.contentWidth / 40 : fontPx * 0.6
    readonly property int cols: forceCols > 0 ? forceCols : Math.max(30, Math.floor(width / cellW))
    readonly property int rows: forceRows > 0 ? forceRows : Math.max(8, Math.floor(height / cellH))
    // fetch's --size: the logo is small inside its 60-column canvas by default, so it is scaled to fill the height (about 1.0 at 12 rows
    // .. 2.0 at 20 rows, at most 2.4 so it never reaches the info column), then multiplied with the Config setting
    readonly property real logoSize: Math.max(0.3, Math.min(5.0, (baseSize > 0 ? baseSize : Math.max(1.0, Math.min(2.4, (rows - 3) / 8.5))) * sizeMul))
    readonly property string cmdSig: rows + "x" + cols + "/" + logoSize.toFixed(2) + "/" + (noInfo ? "n" : "i") + "/" + shadeFlag

    Text {
        id: probe
        // NOT visible: false (an invisible Text is never laid out, contentWidth stays 0). Fully transparent instead.
        opacity: 0
        enabled: false
        x: 0; y: 0
        textFormat: Text.StyledText
        wrapMode: Text.NoWrap
        font.family: fv.monoFamily
        font.pixelSize: fv.fontPx
        text: "<font color=\"#ffffff\">" + "&nbsp;".repeat(40) + "</font>"
    }

    // ---------------------------------------------------------------- ANSI -> colours of the theme
    // 0 black 1 red 2 green 3 yellow 4 blue 5 magenta 6 cyan 7 white. Magenta (fetch's label colour) is the accent, white is logoColor.
    // the colour tables are asked for hundreds of times per frame: remember the result (the key holds the actual theme colour, so a theme change misses)
    property var ansiCache: ({})
    property int ansiCount: 0
    function ansi(n, bright) {
        var c;
        switch (n) {
        case 0: c = rootWindow.themeMuted; break;
        case 1: c = "#F38BA8"; break;
        case 2: c = "#A6E3A1"; break;
        case 3: c = "#F9E2AF"; break;
        case 4: c = "#89B4FA"; break;
        case 5: c = rootWindow.themeAccent; break;
        case 6: c = "#94E2D5"; break;
        default: c = fv.logoColor; break;
        }
        var key = (bright ? "b" : "n") + n + String(c);
        var hit = ansiCache[key];
        if (hit !== undefined) return hit;
        var q = Qt.color(c);
        if (bright) q = Qt.lighter(q, 1.18);
        hit = hex2(q);
        if (ansiCount > 300) { ansiCache = ({}); ansiCount = 0; }
        ansiCache[key] = hit;
        ansiCount++;
        return hit;
    }
    function hx(v) { v = Math.max(0, Math.min(255, v | 0)); return (v < 16 ? "0" : "") + v.toString(16); }
    property var x256Cache: ({})
    function hex2(q) {
        function h(v) { var s = Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16); return s.length < 2 ? "0" + s : s; }
        return "#" + h(q.r) + h(q.g) + h(q.b);
    }
    function xterm256(n) {
        if (n < 8) return ansi(n, false);
        if (n < 16) return ansi(n - 8, true);
        var hit = x256Cache[n];
        if (hit !== undefined) return hit;                // fixed colours (no theme involved): computed once
        if (n >= 232) { var g = (8 + (n - 232) * 10) / 255; hit = hex2(Qt.rgba(g, g, g, 1)); }
        else {
            var i = n - 16, lv = function(v) { return v === 0 ? 0 : (55 + v * 40) / 255; };
            hit = hex2(Qt.rgba(lv(Math.floor(i / 36)), lv(Math.floor(i / 6) % 6), lv(i % 6), 1));
        }
        x256Cache[n] = hit;
        return hit;
    }

    // One frame (the text after ESC[H) -> StyledText. Colours: <font color>. Spaces: &nbsp; (StyledText would not keep normal ones).
    // A coloured BACKGROUND (fetch's colour bar) is drawn as full blocks in that colour (StyledText has no background).
    // Spaces MUST be the &nbsp; entity: StyledText collapses / trims runs of whitespace, and it counts a real U+00A0 character as whitespace
    // too (only the entity survives). Without this every run of spaces shrinks to nothing and the logo ends up glued to the left edge.
    function esc(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/ /g, "&nbsp;"); }
    function piece(txt, fg, bg) {
        if (bg !== "" && txt.replace(/ /g, "") === "") {
            var blocks = "";
            for (var k = 0; k < txt.length; k++) blocks += "\u2588";
            return "<font color=\"" + bg + "\">" + blocks + "</font>";
        }
        return fg !== "" ? "<font color=\"" + fg + "\">" + esc(txt) + "</font>" : esc(txt);
    }
    // recolorLogo: the logo is drawn in logoColor ONLY (every colour fetch gave it is replaced). The logo is everything left of the info
    // column: its start is found from the labels (fetch draws them in magenta, all in the same column). With noInfo it is the whole frame.
    function parseFrame(raw) {
        var lines = raw.split("\r\n");
        var re = /\u001b\[([0-9;?<]*)([A-Za-z])/g;
        var fg = "", bg = "", label = false;   // current colours ("" = default); they continue over the lines like in a terminal
        var rows = [];
        var counts = {};                       // column -> how many label pieces start there
        for (var li = 0; li < lines.length; li++) {
            var line = lines[li], pos = 0, col = 0, row = [], m, t;
            re.lastIndex = 0;
            while ((m = re.exec(line)) !== null) {
                if (m.index > pos) {                                                   // the text before it, in the OLD colours
                    t = line.substring(pos, m.index);
                    row.push({ t: t, fg: fg, bg: bg, col: col });
                    if (label && t.trim() !== "") counts[col] = (counts[col] || 0) + 1;
                    col += t.length;
                }
                pos = m.index + m[0].length;
                if (m[2] !== "m") continue;                                            // cursor / erase codes: ignored
                var a = m[1] === "" ? ["0"] : m[1].split(";");
                for (var i = 0; i < a.length; i++) {
                    var n = parseInt(a[i]) || 0;
                    if (n === 0) { fg = ""; bg = ""; label = false; }
                    else if (n === 39) { fg = ""; label = false; }
                    else if (n === 49) bg = "";
                    else if (n >= 30 && n <= 37) { fg = ansi(n - 30, false); label = (n === 35); }
                    else if (n >= 90 && n <= 97) { fg = ansi(n - 90, true); label = (n === 95); }
                    else if (n >= 40 && n <= 47) bg = ansi(n - 40, false);
                    else if (n >= 100 && n <= 107) bg = ansi(n - 100, true);
                    else if (n === 38 || n === 48) {
                        var c = "";
                        if (a[i + 1] === "5") { c = xterm256(parseInt(a[i + 2]) || 0); i += 2; }
                        else if (a[i + 1] === "2") { c = "#" + hx(parseInt(a[i + 2]) || 0) + hx(parseInt(a[i + 3]) || 0) + hx(parseInt(a[i + 4]) || 0); i += 4; }
                        if (n === 38) { fg = c; label = false; } else bg = c;
                    }
                }
            }
            if (pos < line.length) {
                t = line.substring(pos);
                row.push({ t: t, fg: fg, bg: bg, col: col });
                if (label && t.trim() !== "") counts[col] = (counts[col] || 0) + 1;
            }
            rows.push(row);
        }
        // where the info starts (the column most labels start at); everything left of it is the logo
        var bound = 1e9;
        if (recolorLogo && !noInfo) {
            var best = 0;
            for (var k in counts) if (counts[k] > best) { best = counts[k]; bound = parseInt(k); }
            if (best < 2) bound = 1e9;
        }
        var logoHex = hex2(Qt.color(logoColor));
        var out = [];
        for (var r = 0; r < rows.length; r++) {
            var html = "";
            for (var p = 0; p < rows[r].length; p++) {
                var pc = rows[r][p], f = pc.fg;
                var bgOnly = pc.bg !== "" && pc.t.replace(/ /g, "") === "";
                if (recolorLogo && !bgOnly && pc.col < bound && pc.t.trim() !== "") f = logoHex;
                html += piece(pc.t, f, pc.bg);
            }
            out.push(html);
        }
        return out.join("<br/>");
    }

    function onFrame(data) {
        if (!data) return;
        if (maxFps > 0) {                                           // frame cap: drop the frame before any parsing
            var now = Date.now();
            if (now - lastFrameMs < 1000 / maxFps - 6) return;
            lastFrameMs = now;
        }
        if (data === lastRaw) return;                  // the same frame again (nothing moved): no parse, no new text layout
        lastRaw = data;
        if (data.indexOf("\r\n") < 0) return;          // the first piece (before the first frame) has no lines
        var s = data.length > 60000 ? data.substring(0, 60000) : data;
        if (s.split("\r\n").length < 3) return;
        fv.frameMarkup = fv.parseFrame(s);
    }

    // ---------------------------------------------------------------- running fetch
    function shq(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }

    function startFetch() {
        if (fetchProc.running || fetchBin === "" || failed) return;
        restartTimer.stop();
        startedAt = Date.now();
        fetchProc.cmdLine = "stty rows " + rows + " cols " + cols + " 2>/dev/null; exec " + shq(fetchBin) +
                            " --frames 6000 --height " + (noInfo ? rows : rows - 1) + " --size " + logoSize.toFixed(2) + (noInfo ? " --no-info" : "") +
                            (shadeFlag !== "" ? " --shading-mode " + shadeFlag : "");
        fetchProc.running = true;
    }

    function stopFetch() {
        restartTimer.stop();
        if (!fetchProc.running) return;
        fetchProc.write("q");                  // fetch quits on a single key (and takes `script` with it)
        killTimer.restart();                   // fallback if it did not
    }

    readonly property bool wantRun: run && fetchBin !== "" && !failed
    onWantRunChanged: { if (wantRun) startFetch(); else stopFetch(); }
    onCmdSigChanged: { if (fetchProc.running) resizeTimer.restart(); }
    onFetchBinChanged: { quickExits = 0; failed = false; }
    Component.onCompleted: { if (wantRun) startFetch(); }
    Component.onDestruction: { if (fetchProc.running) fetchProc.write("q"); }

    Process {
        id: fetchProc
        property string cmdLine: ""
        stdinEnabled: true
        command: ["script", "-qfec", cmdLine, "/dev/null"]
        environment: ({ "TERM": "xterm-256color", "COLORTERM": "truecolor" })
        stdout: SplitParser {
            splitMarker: "\u001b[H"
            onRead: (data) => fv.onFrame(data)
        }
        onExited: (code, status) => {
            killTimer.stop();
            if (!fv.wantRun) return;
            // it stopped although it should run: resize (restart) or the frame limit; restart. Quick repeated exits = broken.
            if (Date.now() - fv.startedAt < 1500) fv.quickExits++; else fv.quickExits = 0;
            if (fv.quickExits >= 3) { fv.failed = true; return; }
            restartTimer.restart();
        }
    }
    Timer { id: restartTimer; interval: 250; repeat: false; onTriggered: fv.startFetch() }
    Timer { id: resizeTimer; interval: 300; repeat: false; onTriggered: fv.stopFetch() }
    Timer { id: killTimer; interval: 700; repeat: false; onTriggered: { if (fetchProc.running) fetchProc.running = false; } }

    // ---------------------------------------------------------------- look
    // the fetch screen; the grid (cols x cellW) is centered; a line that is still wider than the item is scaled down instead of cut off
    Text {
        id: screen
        visible: fv.gotFrame
        x: Math.max(0, Math.round((fv.width - fv.cols * fv.cellW) / 2))
        y: 0
        width: fv.cols * fv.cellW
        height: fv.height
        transformOrigin: Item.TopLeft
        scale: contentWidth > fv.width ? fv.width / contentWidth : 1
        textFormat: Text.StyledText
        wrapMode: Text.NoWrap
        text: fv.shownMarkup
        color: fv.mirrorOf ? fv.mirrorOf.fgColor : fv.fgColor
        font.family: fv.monoFamily
        font.pixelSize: fv.fontPx
        lineHeightMode: Text.FixedHeight
        lineHeight: fv.cellH
    }

    // drag = rotate (fetch reads SGR mouse events: press, drag, release; every one is longer than one byte)
    MouseArea {
        anchors.fill: parent
        enabled: fv.interactive
        visible: fv.interactive && screen.visible
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property int lastC: -1
        property int lastR: -1
        function cell(mx, my) {
            var gx = mx - screen.x;
            return { c: Math.max(1, Math.min(fv.cols, Math.floor(gx / (fv.cellW * screen.scale)) + 1)),
                     r: Math.max(1, Math.min(fv.rows, Math.floor(my / fv.cellH) + 1)) };
        }
        onPressed: (mouse) => {
            var p = cell(mouse.x, mouse.y); lastC = p.c; lastR = p.r;
            if (fetchProc.running) fetchProc.write("\u001b[<0;" + p.c + ";" + p.r + "M");
        }
        onPositionChanged: (mouse) => {
            if (!pressed) return;
            var p = cell(mouse.x, mouse.y);
            if (p.c === lastC && p.r === lastR) return;
            lastC = p.c; lastR = p.r;
            if (fetchProc.running) fetchProc.write("\u001b[<32;" + p.c + ";" + p.r + "M");
        }
        onReleased: (mouse) => {
            var p = cell(mouse.x, mouse.y);
            if (fetchProc.running) fetchProc.write("\u001b[<0;" + p.c + ";" + p.r + "m");
        }
    }

    Text {
        visible: fv.showHint && fv.interactive && screen.visible
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        text: I18n.tr("drag to rotate")
        color: rootWindow.themeMuted
        opacity: 0.55
        font.family: rootWindow.uiFont
        font.pixelSize: 9
    }
}
