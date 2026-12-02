import QtQuick
import Quickshell
import Quickshell.Io

// ---------------------------------------------------------------------
// FetchService - the 3D "fetch" logo: where the program is, size / colour / shading / frame rate of its three places, and the
// hand-over between the desktop widget and the lock screen. One instance, rootWindow.fetch.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // The desktop fetch widget while the lock screen is up, per screen name: "" = normal, "live" = still shown (the lock's fetch has not
    // taken over yet), "taken" = hidden, but it keeps RUNNING: the lock screen shows its frames and moves them (one fetch process, so
    // the logo never starts again), "stop" = covered by the lock screen, not running (no widget to take over)
    property var fetchWidgetModes: ({})
    // the desktop widget's FetchView per screen name (the lock screen shows its frames, see FetchView.mirrorOf)
    property var fetchWidgetViews: ({})
    function registerFetchWidget(name, view) {
        var o = {};
        for (var k in fetchWidgetViews) o[k] = fetchWidgetViews[k];
        if (view) o[name] = view; else delete o[name];
        fetchWidgetViews = o;
    }
    function setFetchWidgetMode(name, mode) {
        if (fetchWidgetModes[name] === mode) return;
        var o = {};
        for (var k in fetchWidgetModes) o[k] = fetchWidgetModes[k];
        o[name] = mode;
        fetchWidgetModes = o;
    }
    property bool lockFetchOn: true          // the fetch logo (logo only, no info) under the lock screen clock (Config > Extras)
    property int lockFetchSizePct: 100       // its size in % (100 = automatic)
    property int fetchSizePct: 100           // size of the logo in the control center's fetch tab in % (100 = automatic)
    property int fetchWidgetSizePct: 100     // size of the logo of the fetch desktop widget in % (100 = automatic)
    // colour of the three fetch logos: "auto" (the look each had before) | "accent" | "primary" | "secondary" | "tertiary" | "text" | "#RRGGBB"
    property string fetchColCc: "auto"       // control center > fetch tab
    property string fetchColLock: "auto"     // lock screen
    property string fetchColWidget: "auto"   // desktop widget
    // how fetch shades the 3D relief in each of the three places: "default" (no flag: fetch's own config) | "ascii" | "blocks" | "sextants"
    property string fetchShadeCc: "default"
    property string fetchShadeLock: "default"
    property string fetchShadeWidget: "default"
    // max frames per second of the three fetch logos (0 = every frame; fetch makes 20 a second, so 5 / 10 / 0 are the real steps). Default: full speed everywhere.
    property int fetchFpsCc: 0
    property int fetchFpsLock: 0
    property int fetchFpsWidget: 0
    function fetchFpsValid(v) { var n = parseInt(v); return !isNaN(n) && n >= 0 && n <= 30; }
    property bool fetchShadeOk: false        // this fetch build knows --shading-mode (set by findFetch)
    function fetchShadeValid(v) { return /^(default|ascii|blocks|sextants)$/.test(String(v)); }
    // value for FetchView.shadeMode: an old fetch without the flag always gets "default" (it would refuse to start otherwise)
    function fetchShadeOf(v) { return fetchShadeOk && fetchShadeValid(v) ? String(v) : "default"; }
    function fetchColorValid(v) { return /^(auto|accent|primary|secondary|tertiary|text|#[0-9A-Fa-f]{6})$/.test(String(v)); }
    // spec -> colour; autoColor is what "auto" means in that place
    function fetchColorOf(spec, autoColor) {
        switch (String(spec)) {
        case "accent": return mod.host.themeAccent;
        case "primary": return mod.host.matugen.mgColor("primary", mod.host.themeAccent.toString());
        case "secondary": return mod.host.matugen.mgColor("secondary", mod.host.themeAccent.toString());
        case "tertiary": return mod.host.matugen.mgColor("tertiary", mod.host.themeAccent.toString());
        case "text": return mod.host.themeFg;
        }
        return /^#[0-9A-Fa-f]{6}$/.test(String(spec)) ? spec : autoColor;
    }

    // ---- fetch (https://github.com/areofyl/fetch) ----
    // Searched once shortly after the start (and again on "Check again" / after installing in the fetch tab). The binary must be areofyl's
    // fetch (other programs are also called "fetch"): its help mentions --no-info. "" = not found.
    property string fetchBinPath: ""
    property bool fetchBinChecked: false
    function findFetch() { if (!fetchFindProc.running) fetchFindProc.running = true; }
    Process {
        id: fetchFindProc
        command: ["sh", "-c",
            'for b in "$(command -v fetch 2>/dev/null)" "$HOME/.local/bin/fetch" /usr/local/bin/fetch /usr/bin/fetch; do ' +
            '[ -n "$b" ] && [ -x "$b" ] && "$b" --help 2>&1 | grep -q -- "--no-info" && { echo "$b"; "$b" --help 2>&1 | grep -q -- "--shading-mode" && echo SHADE; exit 0; }; done; echo MISSING']
        stdout: StdioCollector {
            onStreamFinished: {
                var ls = this.text.trim().split("\n");
                var t = ls[0].trim();
                mod.fetchBinPath = (t === "" || t === "MISSING") ? "" : t;
                mod.fetchShadeOk = ls.length > 1 && ls[1].trim() === "SHADE";
                mod.fetchBinChecked = true;
            }
        }
    }
    Timer { interval: 1500; running: true; repeat: false; onTriggered: mod.findFetch() }
}
