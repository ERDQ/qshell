import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io

// ---------------------------------------------------------------------
// SongDownload    (was SongDownload.qml)
// Talks to app.py (Flask) on the server. Lives at the root of shell.qml, like modules/Navidrome.qml,
// so the running download / log survive switching tabs or screens.
// ---------------------------------------------------------------------
Scope {
    id: dl

    // Set in Config > Connections (Server mode): the address of your own app.py (Flask) download service. Nothing is written in the code.
    property string server: ""

    property var library: null          // Navidrome object: a library scan is started when a download finishes

    property var folders: []
    property string folder: ""          // "" = main folder
    property string status: "idle"      // idle | running | done | error
    property string log: ""
    property string error: ""           // connection problem
    property string warning: ""         // server side problem (mutagen / yt-dlp / ffmpeg missing)
    property string jobId: ""

    function _req(method, path, body, cb) {
        if (dl.server === "") { dl.error = "Set the song download address in Config > Connections"; cb(null, 0); return; }
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (xhr.status === 0) { dl.error = "Cannot reach " + dl.server; cb(null, 0); return; }
            dl.error = "";
            var data = null;
            try { data = JSON.parse(xhr.responseText); } catch (e) {}
            cb(data, xhr.status);
        };
        xhr.open(method, dl.server + path);
        if (body !== null) {
            xhr.setRequestHeader("Content-Type", "application/json");
            xhr.send(JSON.stringify(body));
        } else {
            xhr.send();
        }
    }

    function refresh() {
        _req("GET", "/api/folders", null, function(d) {
            if (!d) return;
            dl.folders = d.folders || [];
            if (dl.folder !== "" && dl.folders.indexOf(dl.folder) < 0) dl.folder = "";
        });
        _req("GET", "/api/health", null, function(d) {
            if (!d) return;
            var w = [];
            if (!d.mutagen) w.push("server: pip install mutagen");
            if (!d.ytdlp) w.push("server: yt-dlp missing");
            if (!d.ffmpeg) w.push("server: ffmpeg missing");
            dl.warning = w.join("  |  ");
        });
    }

    function createFolder(name) {
        name = name.trim();
        if (name === "") return;
        _req("POST", "/api/folders", { name: name }, function(d) {
            if (!d || !d.ok) return;
            dl.folders = d.folders || [];
            dl.folder = d.folder;
        });
    }

    function start(url) {
        url = url.trim();
        if (url === "" || status === "running") return;
        log = "";
        jobId = "";
        status = "running";
        _req("POST", "/api/download", { url: url, folder: folder }, function(d, code) {
            if (!d || !d.ok) {
                dl.status = "error";
                dl.log = d && d.error ? d.error : dl.error;
                return;
            }
            dl.jobId = d.job;
        });
    }

    function _poll() {
        if (status !== "running" || jobId === "") return;
        _req("GET", "/api/job", null, function(d) {
            if (!d || d.id !== dl.jobId) return;
            dl.log = d.log;
            if (d.state === "running") return;
            dl.status = d.state === "done" ? "done" : "error";
            dl.refresh();
            if (d.state === "done" && dl.library) dl.library.api("startScan", {}, function() {}, true);
        });
    }

    Timer {
        interval: 1000
        repeat: true
        running: dl.status === "running"
        onTriggered: dl._poll()
    }
}
