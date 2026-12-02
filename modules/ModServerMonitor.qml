import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// ModServerMonitor - the server watcher of Server mode: `ssh <target> podman ps` + ping + temperature / load every few seconds,
// notifications when the server or a container goes down / comes back.
// Created by Core.qml > Core11ServerMonitorSystem (Instantiator) ONLY while Server mode is on (Config > Connections); with it off this file is
// never loaded: no process, no timer. The state it fills (srvState, srvContainers, srvTemp ...) lives on `host` (rootWindow), because the
// control center's Server tab and the island read it from there.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    Component.onCompleted: host.server.srvPrimed = false     // the first poll only sets the baseline (no notifications)

    Process {
        id: srvProc
        command: ["bash", Data.script("server-status.sh")]
        environment: ({ "SRV_TARGET": mod.host.server.srvTarget.trim(), "SRV_HOST": mod.host.server.srvHost })
        stdout: StdioCollector { onStreamFinished: mod.handleSrvResult(this.text) }
    }

    function poll() {
        if (host.server.srvTarget.trim() === "") {
            host.server.srvState = "unknown"; host.server.srvPing = ""; host.server.srvError = ""; host.server.srvRaw = ""; host.server.srvContainers = []; host.server.srvPodmanOk = false;
            return;
        }
        if (!srvProc.running) srvProc.running = true;
    }

    // forget which containers were seen running / down (the ssh target changed)
    function resetTracking() { srvEverUp = ({}); srvDownSince = ({}); }

    // A container only counts as "fell" after it has stayed down for srvGraceMs.
    // `podman restart`, compose recreate etc. pass through exited / stopping / created for a moment: not a crash.
    property var srvEverUp: ({})       // name -> true once it was seen running

    property var srvDownSince: ({})    // name -> ms timestamp when first seen down, -1 = already reported

    readonly property int srvGraceMs: 15000

    function srvTrackDown(items, notify) {
        var now = Date.now();
        var fell = [];
        var seen = {};
        for (var i = 0; i < items.length; i++) {
            var c = items[i];
            seen[c.name] = true;
            var st = c.state;
            if (st === "running" || st === "paused") {
                srvEverUp[c.name] = true;
                delete srvDownSince[c.name];
            } else if (st === "exited" || st === "stopped" || st === "dead" || st === "unknown" || st === "") {
                if (!srvEverUp[c.name]) continue;
                var since = srvDownSince[c.name];
                if (since === undefined) srvDownSince[c.name] = now;
                else if (since > 0 && now - since >= srvGraceMs) {
                    srvDownSince[c.name] = -1;
                    if (notify) fell.push(c);
                }
            }
            // restarting / stopping / created / initialized ...: transient, leave the timers alone
        }
        for (var k in srvEverUp) if (!seen[k]) { delete srvEverUp[k]; delete srvDownSince[k]; }
        return fell;
    }

    function handleSrvResult(txt) {
        // format: PING=<ms|ok|local|down> / --- / <podman ps table> / @@LIST@@ / <name|state|status|image lines> / @@RC@@<code>
        var nl = txt.indexOf("\n---");
        var head = nl >= 0 ? txt.substring(0, nl) : txt;
        var body = nl >= 0 ? txt.substring(nl + 4).replace(/^\r?\n/, "") : "";
        var ping = "";
        var hl = head.split("\n");
        for (var h = 0; h < hl.length; h++) if (hl[h].indexOf("PING=") === 0) ping = hl[h].substring(5).trim();
        if (ping === "") return;    // script could not even start: ignore this round

        var raw = body, listPart = "", rc = -1;
        var li = body.indexOf("@@LIST@@");
        if (li >= 0) {
            raw = body.substring(0, li);
            var rest = body.substring(li + 8);
            var ri = rest.indexOf("@@RC@@");
            if (ri >= 0) { rc = parseInt(rest.substring(ri + 6)); listPart = rest.substring(0, ri); }
            else listPart = rest;
        }
        raw = raw.trim();

        var items = [];
        var ll = listPart.split("\n");
        for (var i = 0; i < ll.length; i++) {
            var l = ll[i].trim();
            if (l === "") continue;
            var p = l.split("|");
            if (p.length >= 4) items.push({ name: p[0], state: p[1].toLowerCase(), status: p[2], image: p[3] });
        }

        if (li >= 0 && rc !== 0 && items.length === 0 && listPart.trim() !== "") raw = listPart.trim();

        var up = ping !== "down";
        if (up) {
            var tm = txt.match(/@@TEMP@@(\d+)/);
            host.server.srvTemp = tm ? parseInt(tm[1]) : -1;
            var lm = txt.match(/@@LOAD@@([0-9.]+)/);
            var nm = txt.match(/@@NPROC@@(\d+)/);
            var nproc = nm ? Math.max(1, parseInt(nm[1])) : 1;
            host.server.srvLoad = lm ? Math.min(100, Math.round(parseFloat(lm[1]) / nproc * 100)) : -1;
        } else { host.server.srvTemp = -1; host.server.srvLoad = -1; }
        var was = host.server.srvState;
        host.server.srvState = up ? "up" : "down";
        host.server.srvPing = (ping === "local" || ping === "ok" || ping === "down") ? "" : ping;
        host.server.srvRaw = up ? raw : "";

        if (host.server.srvPrimed) {
            if (was === "up" && !up) host.pushNotification("Server", "Server isn't responding", host.server.srvTarget.trim() + " did not answer the last check", true);
            else if (was === "down" && up) host.pushNotification("Server", "Server is back", host.server.srvTarget.trim() + " is answering again", false);
        }

        if (up && rc === 0) {
            var fell = srvTrackDown(items, host.server.srvPrimed && host.server.srvPodmanOk);
            host.server.srvContainers = items;
            host.server.srvPodmanOk = true;
            host.server.srvError = "";
            if (fell.length > 0) {
                var names = fell.map(function(c) { return c.name; }).join(", ");
                var msg = names + (fell.length > 1 ? " are down" : " is down");
                if (fell.length === 1 && fell[0].status) msg += " (" + fell[0].status + ")";
                host.pushNotification("Podman", fell.length > 1 ? "Containers down" : "Container down", msg, true);
            }
        } else if (up) {
            host.server.srvError = raw !== "" ? raw.split("\n")[0] : "podman is not reachable";   // old list stays as the baseline
        } else {
            host.server.srvError = "";
        }
        host.server.srvPrimed = true;
    }

    // Background watcher: `podman ps` every 4 s while the Server tab is open, every 20 s otherwise
    Timer {
        interval: (mod.host.ccVisible && mod.host.ccPage === "server") ? 4000 : 20000
        repeat: true
        running: mod.host.settingsLoaded && mod.host.server.srvTarget.trim() !== ""
        triggeredOnStart: true
        onTriggered: mod.poll()
    }
}
