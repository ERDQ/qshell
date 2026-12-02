import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// WifiService - network list and connection actions through nmcli (control center > Wi-Fi)
// One instance, rootWindow.wifi
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- Wi-Fi networks (Wi-Fi tab in the control center, nmcli) ----
    property var nets: []             // [{ ssid, signal, secure, active, saved }]
    property bool listLoaded: false
    property string busySsid: ""      // network that is connecting / disconnecting right now
    property string passFor: ""       // network the password prompt is open for
    property string error: ""         // last failure, shown in the tab header
    property bool scanning: false

    function _unescape(t) { return t.replace(/\\(.)/g, "$1"); }

    Process {
        id: listProc
        command: ["bash", "-c", Data.wifiListScript]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.split("\n");
                var saved = {};
                var best = {};
                for (var i = 0; i < lines.length; i++) {
                    var l = lines[i];
                    if (l.indexOf("K:") === 0) { saved[mod._unescape(l.substring(2))] = true; continue; }
                    if (l.indexOf("N:") !== 0) continue;
                    l = l.substring(2);
                    // IN-USE:SIGNAL:SECURITY:SSID (the SSID is last because it may contain escaped colons)
                    var c1 = l.indexOf(":"), c2 = l.indexOf(":", c1 + 1), c3 = l.indexOf(":", c2 + 1);
                    if (c1 < 0 || c2 < 0 || c3 < 0) continue;
                    var ssid = mod._unescape(l.substring(c3 + 1));
                    if (ssid === "") continue;
                    var sec = l.substring(c2 + 1, c3).trim();
                    var n = { ssid: ssid, signal: parseInt(l.substring(c1 + 1, c2)) || 0, secure: (sec !== "" && sec !== "--"),
                              active: l.substring(0, c1).trim() === "*", saved: false };
                    var o = best[ssid];
                    if (!o || n.active || (!o.active && n.signal > o.signal)) best[ssid] = n;
                }
                var arr = [];
                for (var k in best) { best[k].saved = saved[k] === true; arr.push(best[k]); }
                arr.sort(function(a, b) { return (b.active - a.active) || (b.saved - a.saved) || (b.signal - a.signal) || a.ssid.localeCompare(b.ssid); });
                mod.nets = arr;
                mod.listLoaded = true;
                mod.scanning = false;
            }
        }
    }

    Process {
        id: actProc
        property string act: ""
        property string ssid: ""
        property string pass: ""
        environment: ({ "WIFI_ACT": act, "WIFI_SSID": ssid, "WIFI_PASS": pass })
        command: act === "" ? [] : ["bash", "-c", Data.wifiActScript]
        onExited: (code, status) => {
            var a = actProc.act;
            actProc.pass = "";
            if (a === "rescan") { mod.scanning = false; mod.refresh(false); return; }
            mod.busySsid = "";
            if (code !== 0) {
                if (a === "up") { mod.passFor = actProc.ssid; mod.error = I18n.tr("Could not connect: enter the password again"); }
                else if (a === "connectpw") mod.error = I18n.tr("Could not connect: wrong password?");
                else if (a === "open") mod.error = I18n.tr("Could not connect");
            } else {
                mod.error = "";
                mod.passFor = "";
            }
            mod.refresh(false);
            mod.host.statusRefreshTimer.restart();      // updates the Wi-Fi tile subtitle too
        }
    }

    function refresh(rescan) {
        if (rescan && !actProc.running && mod.host.wifiOn) {
            scanning = true;
            actProc.act = "rescan"; actProc.ssid = ""; actProc.pass = "";
            actProc.running = true;
        }
        if (!listProc.running) listProc.running = true;
    }

    function _run(act, ssid, pass) {
        if (actProc.running) return;
        busySsid = ssid;
        error = "";
        actProc.act = act; actProc.ssid = ssid; actProc.pass = pass || "";
        Qt.callLater(function() { actProc.running = true; });
    }

    // click on a network: connected -> disconnect, saved -> connect, open -> connect, secured -> ask for the password
    function click(n) {
        if (busySsid !== "" || actProc.running) return;
        if (!mod.host.wifiOn) { mod.host.toggleWifi(); return; }
        if (n.active) _run("disconnect", n.ssid);
        else if (n.saved) _run("up", n.ssid);
        else if (!n.secure) _run("open", n.ssid);
        else { passFor = (passFor === n.ssid) ? "" : n.ssid; error = ""; }
    }

    function connectWithPassword(ssid, pass) {
        if (pass === "") return;
        passFor = "";
        _run("connectpw", ssid, pass);
    }

    function forget(n) { if (n.saved) _run("forget", n.ssid); }
}
