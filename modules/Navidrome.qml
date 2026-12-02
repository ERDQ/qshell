import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io

// ---------------------------------------------------------------------
// Navidrome    (was Navidrome.qml)
// Navidrome client (Subsonic API for browsing, mpv for playback).
// ---------------------------------------------------------------------
Scope {
    id: nd

    // ======================= CONNECTION =======================
    // Set in Config > Connections (Server mode). Nothing is written in the code.
    property string server: ""
    property string user: ""
    property string password: ""
    // ==========================================================

    // Subsonic token auth: t = md5(password + salt). The salt is generated once per shell start.
    readonly property string salt: Math.random().toString(36).substring(2, 12)
    readonly property string token: Qt.md5(password + salt)
    readonly property string stateFile: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state"))
                                        + "/quickshell/navidrome-state.json"
    readonly property string sockPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/qs-navidrome-mpv.sock"

    // ---------------------------- playback state ----------------------------
    property var queue: []              // song rows, in the same order as mpv's playlist
    property int index: -1              // current position in queue (-1 = nothing loaded)
    property bool paused: false
    property real pos: 0                // seconds, refreshed once a second while playing
    property real len: 0                // seconds reported by mpv
    property string repeatMode: "off"   // off | all | one
    property string error: ""
    property bool loading: false
    property bool mpvLoaded: false      // false after a restore: queue is known, but not yet loaded into mpv
    property real resumePos: 0          // position to seek to when a restored queue starts playing

    readonly property var current: (index >= 0 && index < queue.length) ? queue[index] : null
    readonly property bool active: current !== null
    readonly property bool playing: active && !paused
    readonly property real lenSec: len > 0 ? len : (current ? current.duration : 0)
    readonly property real remainSec: Math.max(0, lenSec - pos)
    readonly property real progress: lenSec > 0 ? Math.min(1, pos / lenSec) : 0
    readonly property string coverSmall: current ? coverUrl(current.cover, 200) : ""
    readonly property string coverBig: current ? coverUrl(current.cover, 400) : ""

    // ---------------------------- browse state ----------------------------
    property var items: []              // rows: { kind: album|song, id, title, sub, cover, ... }
    property string title: ""
    property string section: "newest"   // newest | recent | search
    property var navStack: []
    property int reqSeq: 0
    property bool loadedOnce: false
    property string openKind: ""        // album while inside one, else ""
    property string openId: ""
    property string openTitle: ""
    property var albumOrder: []         // albums of the last album list that was browsed
    property var playAlbumOrder: []     // snapshot of albumOrder taken when playback was started
    property int albumSeq: 0
    property string searchDoneQuery: ""     // the query the current search results belong to (the launcher shows "Loading" until it matches)
    property string searchFailedQuery: ""
    property string pendingAlbumId: ""  // album that is being loaded by an album switch (so quick double presses move on twice)
    property int orderSeq: 0
    property var browseItems: []        // last normal (non search) list: what is shown again after a search is cleared
    property string browseTitle: ""
    property string browseSection: "newest"

    readonly property bool canBack: navStack.length > 0
    readonly property bool itemsAreSongs: {
        if (items.length === 0) return false;
        for (var i = 0; i < items.length; i++) if (items[i].kind !== "song") return false;
        return true;
    }

    // =========================== helpers ===========================
    function fmt(sec) {
        sec = Math.max(0, Math.floor(sec || 0));
        var h = Math.floor(sec / 3600), m = Math.floor(sec % 3600 / 60), s = sec % 60;
        return (h > 0 ? h + ":" + (m < 10 ? "0" : "") + m : m) + ":" + (s < 10 ? "0" : "") + s;
    }

    function _auth() {
        return "u=" + encodeURIComponent(user) + "&t=" + token + "&s=" + salt + "&v=1.16.1&c=quickshell&f=json";
    }

    function apiUrl(endpoint, params) {
        var q = _auth();
        for (var k in params) q += "&" + k + "=" + encodeURIComponent(params[k]);
        return server + "/rest/" + endpoint + ".view?" + q;
    }

    function coverUrl(id, size) {
        if (id === undefined || id === null || id === "") return "";
        return apiUrl("getCoverArt", { id: id, size: size });
    }

    function streamUrl(id) { return apiUrl("stream", { id: id, format: "raw" }); }

    function api(endpoint, params, cb, quiet) {
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (xhr.status !== 200) {
                if (!quiet) error = xhr.status === 0 ? "Cannot reach " + server : "HTTP " + xhr.status;
                cb(null);
                return;
            }
            try {
                var r = JSON.parse(xhr.responseText)["subsonic-response"];
                if (r.status !== "ok") {
                    if (!quiet) error = r.error ? r.error.message : "Server error";
                    cb(null);
                    return;
                }
                if (!quiet) error = "";
                cb(r);
            } catch (e) {
                if (!quiet) error = "Bad response from server";
                cb(null);
            }
        };
        xhr.open("GET", apiUrl(endpoint, params));
        xhr.send();
    }

    function _album(a) {
        return { kind: "album", id: a.id, title: a.name || a.title || "?",
                 sub: (a.artist || "") + (a.year ? " \u00B7 " + a.year : ""), cover: a.coverArt || a.id };
    }
    function _song(s) {
        return { kind: "song", id: s.id, title: s.title || "?", artist: s.artist || "", album: s.album || "", albumId: s.albumId || "",
                 sub: (s.artist || "") + (s.album ? " \u00B7 " + s.album : ""),
                 cover: s.coverArt || s.albumId || s.id, duration: s.duration || 0 };
    }

    // =========================== browsing ===========================
    function ensureLoaded() {
        if (loadedOnce) return;
        if (!stateReady) { wantLoad = true; return; }
        var c = restoreCtx;
        restoreCtx = null;
        if (section === "search" || section !== "recent") section = "newest";
        loadSection(section);
        if (c && c.id) afterLoad = function() { _openContainer(c.kind, c.id, c.title); };
    }

    property var afterLoad: null

    function _finish(seq, rows, ttl) {
        if (seq !== reqSeq) return false;
        loading = false;
        items = rows;
        title = ttl;
        loadedOnce = true;
        if (section !== "search") {
            browseItems = rows; browseTitle = ttl; browseSection = section;
            var albs = rows.filter(function(r) { return r.kind === "album"; });
            if (albs.length > 0) albumOrder = albs;     // album switching follows normal lists, not search results
        }
        var f = afterLoad;
        afterLoad = null;
        if (f) f();
        return true;
    }

    function loadSection(sec) {
        if (sec !== "recent") sec = "newest";
        section = sec;
        navStack = [];
        openKind = ""; openId = ""; openTitle = "";
        afterLoad = null;
        loading = true;
        var seq = ++reqSeq;
        api("getAlbumList2", { type: sec, size: 60 }, function(r) {
            if (!r) { if (seq === reqSeq) loading = false; return; }
            _finish(seq, (r.albumList2.album || []).map(_album), sec === "newest" ? "Newest albums" : "Recently played");
        });
    }

    function search(q) {
        q = String(q).trim();
        if (q === "") return;
        section = "search";
        navStack = [];
        openKind = ""; openId = ""; openTitle = "";
        afterLoad = null;
        loading = true;
        var seq = ++reqSeq;
        api("search3", { query: q, albumCount: 8, songCount: 30, artistCount: 0 }, function(r) {
            if (!r) { if (seq === reqSeq) { loading = false; searchFailedQuery = q; } return; }
            var s = r.searchResult3 || {};
            if (seq === reqSeq) { searchDoneQuery = q; searchFailedQuery = ""; }
            _finish(seq, (s.album || []).map(_album).concat((s.song || []).map(_song)), "Search: " + q);
        });
    }

    // Removes the search from the tab: back to the list that was there before (also when an album from the results is open)
    function clearSearch() {
        if (section !== "search") return;
        reqSeq++;
        loading = false;
        searchDoneQuery = ""; searchFailedQuery = "";
        section = browseSection;
        if (navStack.length === 0) {
            if (browseItems.length > 0) {
                items = browseItems; title = browseTitle;
                openKind = ""; openId = ""; openTitle = "";
            } else loadSection(browseSection);
        } else {
            navStack = [{ items: browseItems, title: browseTitle }].concat(navStack.slice(1));
        }
    }

    function openRow(i) {
        var row = items[i];
        if (!row) return;
        if (row.kind === "song") { _playFromRow(i); return; }
        _openContainer(row.kind, row.id, row.title);
    }

    function _openContainer(kind, id, ttl) {
        var prev = { items: items, title: title };
        var seq = ++reqSeq;
        loading = true;
        api("getAlbum", { id: id }, function(r) {
            if (seq !== reqSeq) return;
            loading = false;
            if (!r) return;
            navStack = navStack.concat([prev]);
            items = (r.album.song || []).map(_song);
            title = ttl;
            openKind = kind; openId = id; openTitle = ttl;
        });
    }

    function back() {
        if (navStack.length === 0) return;
        var p = navStack[navStack.length - 1];
        navStack = navStack.slice(0, -1);
        reqSeq++;
        loading = false;
        items = p.items;
        title = p.title;
        if (navStack.length === 0) { openKind = ""; openId = ""; openTitle = ""; }
    }

    // =========================== playback ===========================
    function _playFromRow(i) {
        var songs = [], start = 0;
        for (var k = 0; k < items.length; k++) {
            if (items[k].kind !== "song") continue;
            if (k === i) start = songs.length;
            songs.push(items[k]);
        }
        playAlbumOrder = albumOrder.slice();
        playSongs(songs, start);
    }

    function playAll() {
        var songs = [];
        for (var k = 0; k < items.length; k++) if (items[k].kind === "song") songs.push(items[k]);
        playAlbumOrder = albumOrder.slice();
        playSongs(songs, 0);
    }

    // ---- album navigation (next / previous album in the list you started from) ----
    function _albums() { return playAlbumOrder.length > 0 ? playAlbumOrder : albumOrder; }

    // Position of the playing album (or of the one that is just being loaded) in the album order, -1 if it is not in it
    function _albumPos() {
        var a = _albums();
        var id = pendingAlbumId !== "" ? pendingAlbumId : ((current && current.albumId) ? current.albumId : "");
        if (id !== "") {
            for (var i = 0; i < a.length; i++) if (a[i].id === id) return i;
            return -1;
        }
        if (!current) return -1;
        for (var j = 0; j < a.length; j++) if (a[j].title === current.album) return j;
        return -1;
    }

    // Calls cb(position). When the album is not in the list playback was started from (a song from a search, an old restored
    // queue, ...) the library, sorted by name, becomes the album order instead of doing nothing.
    function _withAlbumPos(cb) {
        var p = _albumPos();
        if (p >= 0) { cb(p); return; }
        if (!current && pendingAlbumId === "") return;
        var seq = ++orderSeq;
        api("getAlbumList2", { type: "alphabeticalByName", size: 500 }, function(r) {
            if (seq !== orderSeq || !r) return;
            playAlbumOrder = (r.albumList2.album || []).map(_album);
            var q = _albumPos();
            if (q >= 0) cb(q);
        });
    }

    // Shows an album in the tab (so an open Navidrome tab follows album changes made with the FIFO):
    // the list you came from stays on the back stack.
    function _showAlbum(a, songs) {
        if (navStack.length === 0) navStack = [{ items: items, title: title }];
        reqSeq++;
        loading = false;
        items = songs;
        title = a.title;
        openKind = "album"; openId = a.id; openTitle = a.title;
    }

    // Plays an album row from its first song and shows it in the tab.
    function playAlbum(a) {
        if (!a) return;
        var seq = ++albumSeq;
        pendingAlbumId = a.id;
        api("getAlbum", { id: a.id }, function(r) {
            if (seq !== albumSeq) return;
            pendingAlbumId = "";
            if (!r) return;
            var songs = (r.album.song || []).map(_song);
            playSongs(songs, 0);
            _showAlbum(a, songs);
        });
    }

    // Row i of the current list is an album: play it (used by the launcher's music mode)
    function playAlbumRow(i) {
        playAlbumOrder = albumOrder.slice();
        playAlbum(items[i]);
    }

    function _playAlbumAt(i) {
        var a = _albums();
        if (i < 0 || i >= a.length) return;
        playAlbum(a[i]);
    }

    function nextAlbum() {
        _withAlbumPos(function(p) {
            var n = _albums().length;
            if (p + 1 < n) _playAlbumAt(p + 1);
            else if (repeatMode === "all") _playAlbumAt(0);
        });
    }

    function prevAlbum() {
        _withAlbumPos(function(p) {
            var n = _albums().length;
            if (p > 0) _playAlbumAt(p - 1);
            else if (repeatMode === "all") _playAlbumAt(n - 1);
        });
    }

    function playSongs(list, start) {
        if (list.length === 0) return;
        if (start < 0 || start >= list.length) start = 0;
        // Keep the whole list so prev() can go back before the clicked song.
        queue = list.slice();
        _loadQueue(start, 0);
    }

    function _loadQueue(idx, startPos) {
        if (queue.length === 0 || idx < 0 || idx >= queue.length) return;
        mpvLoaded = true;
        index = idx;
        pos = startPos;
        len = 0;
        paused = false;
        scrobbled = false;
        seekIndex = startPos > 0 ? idx : -1;
        seekTo = startPos;
        _cmd(["loadfile", streamUrl(queue[0].id), "replace"]);
        for (var i = 1; i < queue.length; i++) _cmd(["loadfile", streamUrl(queue[i].id), "append"]);
        if (idx > 0) _cmd(["set_property", "playlist-pos", idx]);
        _cmd(["set_property", "pause", false]);
    }

    function togglePause() {
        if (!active) return;
        if (!mpvLoaded) { _loadQueue(index, resumePos); return; }
        paused = !paused;
        _cmd(["set_property", "pause", paused]);
    }

    function next() {
        if (!active) return;
        if (!mpvLoaded) {
            if (index + 1 < queue.length) _loadQueue(index + 1, 0);
            else if (repeatMode === "all") _loadQueue(0, 0);
            return;
        }
        _cmd(["playlist-next"]);
    }

    function prev() {
        if (!active) return;
        if (!mpvLoaded) {
            if (pos > 3 || index <= 0) { pos = 0; resumePos = 0; _save(); }
            else _loadQueue(index - 1, 0);
            return;
        }
        if (pos > 3 || index <= 0) { pos = 0; _cmd(["seek", 0, "absolute"]); }
        else _cmd(["playlist-prev"]);
    }

    function seekFrac(f) {
        if (!active || lenSec <= 0) return;
        var s = Math.max(0, Math.min(1, f)) * lenSec;
        pos = s;
        if (!mpvLoaded) { resumePos = s; _save(); return; }
        _cmd(["seek", s, "absolute"]);
    }

    function cycleRepeat() {
        repeatMode = repeatMode === "off" ? "all" : (repeatMode === "all" ? "one" : "off");
        _applyRepeat();
    }

    function _applyRepeat() {
        if (sock.connected) { _applyRepeatNow(); sock.flush(); }
    }

    property bool scrobbled: false
    function _maybeScrobble() {
        if (scrobbled || !current || lenSec <= 0) return;
        if (pos >= Math.min(30, lenSec / 2)) {
            scrobbled = true;
            api("scrobble", { id: current.id, submission: "true" }, function(r) {}, true);
        }
    }

    // =========================== persistence ===========================
    property bool stateReady: false
    property bool wantLoad: false
    property var restoreCtx: null
    property var _lastPlay: null
    property int seekIndex: -1
    property real seekTo: 0
    property int saveTick: 0

    function _save() { if (stateReady) saveTimer.restart(); }

    function _doSave() {
        if (!stateReady) return;
        if (index >= 0 && queue.length > 0) _lastPlay = { queue: queue, index: index, pos: pos };
        var lp = _lastPlay;
        var st = {
            v: 1,
            repeat: repeatMode,
            // Search results are never persisted: after a shell restart you get the normal list.
            section: section === "search" ? "newest" : section,
            openKind: section === "search" ? "" : openKind,
            openId: section === "search" ? "" : openId,
            openTitle: section === "search" ? "" : openTitle,
            queue: lp ? lp.queue : [],
            index: lp ? lp.index : -1,
            pos: lp ? lp.pos : 0
        };
        stateWriter.setText(JSON.stringify(st));
    }

    function _restore(text) {
        var st = {};
        try { st = JSON.parse(text) || {}; } catch (e) { st = {}; }

        if (st.repeat === "off" || st.repeat === "all" || st.repeat === "one") repeatMode = st.repeat;
        if (typeof st.section === "string" && st.section !== "" && st.section !== "search") section = st.section;
        if (st.openId && st.section !== "search") restoreCtx = { kind: st.openKind, id: st.openId, title: st.openTitle || "" };

        if (!mpvLoaded && queue.length === 0 && Array.isArray(st.queue) && st.queue.length > 0
                && typeof st.index === "number" && st.index >= 0 && st.index < st.queue.length) {
            queue = st.queue;
            index = st.index;
            pos = st.pos > 0 ? st.pos : 0;
            resumePos = pos;
            paused = true;
            _lastPlay = { queue: queue, index: index, pos: pos };
        }

        stateWriter.path = stateFile;
        stateReady = true;
        if (wantLoad) { wantLoad = false; ensureLoaded(); }
    }

    onRepeatModeChanged: _save()
    onQueueChanged: _save()
    onIndexChanged: if (index >= 0) _save()
    onPausedChanged: _save()
    onSectionChanged: _save()
    onOpenIdChanged: _save()

    Process {
        id: stateInit
        running: true
        command: ["bash", "-c",
            "f=\"$1\"; mkdir -p \"$(dirname \"$f\")\"; [ -f \"$f\" ] || echo '{}' > \"$f\"; cat \"$f\"",
            "_", nd.stateFile]
        stdout: StdioCollector { onStreamFinished: nd._restore(text) }
    }

    FileView { id: stateWriter }

    Timer {
        id: saveTimer
        interval: 500
        onTriggered: nd._doSave()
    }

    // =========================== mpv backend ===========================
    property var pending: []
    property int connectTries: 0

    function _cmd(arr) { _send(JSON.stringify({ command: arr })); }

    function _send(line) {
        if (sock.connected) {
            sock.write(line + "\n");
            sock.flush();
        } else {
            pending.push(line);
            _ensureMpv();
        }
    }

    function _ensureMpv() {
        if (!mpvProc.running) mpvProc.running = true;
        if (!connectTimer.running) { connectTries = 0; connectTimer.start(); }
    }

    function _poll() {
        if (!sock.connected) return;
        sock.write(JSON.stringify({ command: ["get_property", "time-pos"], request_id: 7 }) + "\n");
        sock.flush();
    }

    function _reset() {
        index = -1;
        pos = 0;
        len = 0;
        paused = false;
    }

    function _onConnected(c) {
        if (!c) {
            _reset();
            return;
        }
        connectTimer.stop();
        error = "";
        var obs = [[1, "playlist-pos"], [2, "pause"], [3, "duration"], [4, "idle-active"]];
        for (var i = 0; i < obs.length; i++)
            sock.write(JSON.stringify({ command: ["observe_property", obs[i][0], obs[i][1]] }) + "\n");
        _applyRepeatNow();
        for (var j = 0; j < pending.length; j++) sock.write(pending[j] + "\n");
        pending = [];
        sock.flush();
    }

    function _applyRepeatNow() {
        sock.write(JSON.stringify({ command: ["set_property", "loop-playlist", repeatMode === "all" ? "inf" : "no"] }) + "\n");
        sock.write(JSON.stringify({ command: ["set_property", "loop-file", repeatMode === "one" ? "inf" : "no"] }) + "\n");
    }

    function _onLine(line) {
        var m;
        try { m = JSON.parse(line); } catch (e) { return; }
        if (m.event === "file-loaded") {
            if (seekTo > 0 && index === seekIndex) {
                var target = seekTo;
                seekTo = 0; seekIndex = -1;
                pos = target;
                _cmd(["seek", target, "absolute"]);
            }
        } else if (m.event === "property-change") {
            if (m.name === "playlist-pos") {
                var p = (typeof m.data === "number") ? m.data : -1;
                if (p !== index) { index = p; pos = 0; len = 0; scrobbled = false; _poll(); }
            } else if (m.name === "pause") {
                paused = (m.data === true);
                _poll();
            } else if (m.name === "duration") {
                len = (typeof m.data === "number") ? m.data : 0;
            } else if (m.name === "idle-active") {
                if (m.data === true) _reset();
            }
        } else if (m.request_id === 7 && m.error === "success" && typeof m.data === "number") {
            pos = m.data;
            _maybeScrobble();
            if (++saveTick >= 5) { saveTick = 0; _save(); }
        }
    }

    Socket {
        id: sock
        path: nd.sockPath
        parser: SplitParser { onRead: (line) => nd._onLine(line) }
        onConnectedChanged: nd._onConnected(connected)
    }

    Process {
        id: mpvProc
        command: ["bash", "-c",
            "rm -f '" + nd.sockPath + "'; exec mpv --idle=yes --no-video --no-terminal --force-window=no " +
            "--audio-display=no --really-quiet --ytdl=no --audio-client-name=qs-navidrome " +
            "--ao=pipewire,pulse,alsa --gapless-audio=yes " +
            "--no-config --load-scripts=no --osc=no --vid=no --sub-auto=no " +
            "--cache=no --demuxer-readahead-secs=0 --demuxer-max-bytes=256KiB " +
            "--demuxer-max-back-bytes=0 --audio-buffer=0.1 " +
            "--input-ipc-server='" + nd.sockPath + "'"
        ]
        onRunningChanged: if (!running) { nd.mpvLoaded = false; nd._reset(); }
    }

    Timer {
        id: connectTimer
        interval: 200
        repeat: true
        onTriggered: {
            if (sock.connected) { stop(); return; }
            nd.connectTries++;
            if (nd.connectTries > 50) {
                stop();
                nd.pending = [];
                nd.error = "Could not start mpv (is it installed?)";
                return;
            }
            sock.connected = false;
            sock.connected = true;
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: sock.connected && nd.active && !nd.paused
        onTriggered: nd._poll()
    }
}
