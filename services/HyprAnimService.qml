import QtQuick
import Quickshell
import Quickshell.Io

// ---------------------------------------------------------------------
// HyprAnimService - reads the workspace animation (speed, curve, style) out of the Hyprland Lua config.
// One instance, rootWindow.hyprAnim.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    property bool hyprLoaded: false
    property bool hyprWsEnabled: true
    property real hyprWsSpeed: 4
    property int hyprWsOver10: 0
    property bool hyprWsLinear: false
    property string hyprWsStyle: ""
    property string hyprWsCurve: ""

    // ---- Hyprland (0.55+ Lua config): read the workspace animation out of hyprland.lua ----
    // Reads every *.lua under ~/.config/hypr (symlinks followed, so home-manager / Nix setups work) and looks for
    // hl.animation({ leaf = "workspaces", ... }) and the hl.curve(...) it refers to.
    function reloadHyprAnim() { if (!hyprAnimProc.running) hyprAnimProc.running = true; }

    Process {
        id: hyprAnimProc
        running: true
        command: ["bash", "-c", "d=\"${XDG_CONFIG_HOME:-$HOME/.config}/hypr\"; find -L \"$d\" -name '*.lua' -type f -exec cat {} + 2>/dev/null; true"]
        stdout: StdioCollector { onStreamFinished: mod.parseHyprAnim(this.text) }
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
}
