import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// LauncherService - what the launcher shows for a query: apps (ordered by use), calculator, web, files, commands, clipboard, panels.
// One instance, rootWindow.launcher.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    property alias launcherUnlockTimer: launcherUnlockTimer

    function safeEval(expr) {
        var s = expr.trim();
        if (!/^[\d+\-*\/().\s]+$/.test(s)) return "...";
        var tokens = s.match(/(\d+\.?\d*|[+\-*\/()])/g);
        if (!tokens) return "...";
        try {
            var stack = [], ops = [], prec = {"+":1,"-":1,"*":2,"/":2};
            function applyOp() {
                var b = stack.pop(), a = stack.pop(), op = ops.pop();
                if (op==="+") stack.push(a+b);
                else if (op==="-") stack.push(a-b);
                else if (op==="*") stack.push(a*b);
                else if (op==="/") stack.push(b!==0 ? a/b : NaN);
            }
            for (var i=0;i<tokens.length;i++) {
                var t = tokens[i];
                if (/^[\d.]/.test(t)) {
                    stack.push(parseFloat(t));
                } else if (t==="(") {
                    ops.push(t);
                } else if (t===")") {
                    while (ops.length && ops[ops.length-1]!=="(") applyOp();
                    ops.pop();
                } else {
                    while (ops.length && ops[ops.length-1]!=="(" && prec[ops[ops.length-1]]>=prec[t]) applyOp();
                    ops.push(t);
                }
            }
            while (ops.length) applyOp();
            var r = stack[0];
            if (r === undefined || isNaN(r) || !isFinite(r)) return "...";
            return (Math.round(r*1e10)/1e10).toString();
        } catch(e) { return "..."; }
    }

    // ---- Launcher: real app names + icons + usage ordering ----
    property string launcherQuery: ""

    property bool wpModePrev: false

    // "w/" mode: rescan folders on every entry (and every time the launcher opens)
    onLauncherQueryChanged: {
        if (launcherIsNavi) naviSearchTimer.restart(); else naviSearchTimer.stop();
        var isW = launcherQuery.trim().startsWith("w/");
        if (isW && !wpModePrev) mod.host.rescanWallpaperDirs();
        wpModePrev = isW;
    }

    Connections {
        target: mod.host
        function onLauncherVisibleChanged() {
        if (mod.host.launcherVisible) {
            // lock typing from the very first moment (before the island even starts to open), not only once launcherOn is true
            launcherInputLocked = true;
            launcherGuard = true;
            launcherGuardTimer.restart();
            if (launcherQuery.trim().startsWith("w/")) mod.host.rescanWallpaperDirs();
        } else {
            mod.host.launcherPrefill = "";
            naviSearchTimer.stop();
            // a search done from the launcher does not stay in the Navidrome tab ("Search: ..." title, result list)
            if (naviSearchUsed) { naviSearchUsed = false; if (mod.host.navidrome) mod.host.navidrome.clearSearch(); }
            wpModePrev = false;
            launcherUnlockTimer.stop();
            launcherGuardTimer.stop();
            launcherInputLocked = false;
            launcherGuard = false;
        }
    }
    }

    readonly property var launcherResults: buildLauncherResults(launcherQuery)

    // Typing is ignored while the island is still morphing open: results changing mid-animation made the bar glitch.
    property bool launcherInputLocked: false

    Timer {
        id: launcherUnlockTimer
        interval: Math.max(0, mod.host.morphMs + 50 - 70)     // 70 ms shorter than before
        repeat: false
        onTriggered: mod.launcherInputLocked = false
    }

    // Failsafe: whatever happens, typing is unlocked again after this long, so it can never stay locked forever
    property bool launcherGuard: false

    Timer {
        id: launcherGuardTimer
        interval: mod.host.morphMs + mod.host.slideMs + 800
        repeat: false
        onTriggered: { mod.launcherGuard = false; mod.launcherInputLocked = false; }
    }

    function matchScore(q, name, id, generic) {
        if (name.indexOf(q) === 0) return 100;
        if (name.indexOf(" " + q) >= 0) return 80;
        if (name.indexOf(q) >= 0) return 60;
        if (id.indexOf(q) >= 0) return 40;
        if (generic.indexOf(q) >= 0) return 30;
        return -1;
    }

    function buildLauncherResults(qRaw) {
        var qOriginal = qRaw.trim();

        // "\" prefix: jump straight to a control center tab (e.g. \colors, \server, \picker)
        if (qOriginal.charAt(0) === "\\") return mod.host.ccTabResults(qOriginal.substring(1).trim().toLowerCase());

        // If it starts with w/, list the folders under ~/Wallpapers
        if (qOriginal.startsWith("w/")) {
            var filterText = qOriginal.substring(2).trim().toLowerCase();
            var results = [];

            // "w/live": the Steam workshop wallpapers (appid 431960)
            if (filterText === "" || "live".indexOf(filterText) === 0) {
                results.push({
                    kind: "wp_live",
                    key: "wp_live",
                    name: I18n.tr("Live wallpapers"),
                    sub: "Steam Workshop (431960)",
                    icon: "preferences-desktop-wallpaper",
                    entry: null,
                    exec: "live",
                    rank: 110
                });
            }

            // ~/Downloads can be chosen too (w/down). Its images and mp4 files then fill the picker, like any other folder.
            if (filterText === "" || "downloads".indexOf(filterText) === 0) {
                results.push({
                    kind: "wp_dir",
                    key: "wp_dir_downloads",
                    name: I18n.tr("Wallpaper: ") + "Downloads",
                    sub: "~/Downloads",
                    icon: "󰸉",
                    entry: null,
                    exec: "Downloads",
                    path: Quickshell.env("HOME") + "/Downloads",
                    rank: 100
                });
            }

            for (var i = 0; i < mod.host.wallpaperSubfolders.length; i++) {
                var folderName = mod.host.wallpaperSubfolders[i];
                if (filterText === "" || folderName.toLowerCase().includes(filterText)) {
                    results.push({
                        kind: "wp_dir",
                        key: "wp_dir_" + folderName,
                        name: I18n.tr("Wallpaper: ") + folderName,
                        sub: "~/wallpapers/" + folderName,
                        icon: "󰸉",
                        entry: null,
                        exec: folderName,
                        rank: 100
                    });
                }
            }

            return results;
        }

        // "m/" + words: Navidrome music search (songs and albums)
        if (/^m\//i.test(qOriginal)) return naviResults();

        // "clipboard" / "clip" (optionally followed by a filter word): the last clipLauncherCount copied texts
        var cm = /^(clipboard|clip)(?:\s+(.*))?$/i.exec(qOriginal);
        if (cm) return clipboardResults((cm[2] || "").trim().toLowerCase());

        var q = qOriginal.toLowerCase();
        var entries = DesktopEntries.applications.values;
        var out = [];
        var known = {};
        for (var i = 0; i < entries.length; i++) {
            var e = entries[i];
            if (e.noDisplay) continue;
            var id = e.id || "";
            var lid = id.toLowerCase();
            known[lid] = true;
            if (e.command && e.command.length > 0) known[String(e.command[0]).split("/").pop().toLowerCase()] = true;
            var use = mod.host.appUsageCount[id] || 0;
            var score = 0;
            if (q === "") {
                if (use <= 0) continue;
            } else {
                score = matchScore(q, (e.name || "").toLowerCase(), lid, (e.genericName || "").toLowerCase());
                if (score < 0) continue;
            }
            out.push({ kind: "app", key: id, name: e.name || id, sub: e.genericName || e.comment || id,
                       icon: e.icon || "", entry: e, exec: "", rank: score + Math.min(use * 2, 30) + (q === "" ? use : 0) });
        }
        if (q !== "") {
            // built-in Config app: type "config" in the launcher
            var cs = matchScore(q, "config", "shell-config", "settings configuration preferences appearance ayarlar");
            if (cs >= 0) out.push({ kind: "config_app", key: "shell_config", name: "Config", sub: I18n.tr("Shell settings"), icon: "preferences-system",
                                    entry: null, exec: "", rank: cs + 25 });
            for (var j = 0; j < mod.host.appList.length; j++) {
                var a = mod.host.appList[j];
                var la = a.filename.toLowerCase();
                if (known[la]) continue;
                var s = matchScore(q, a.name.toLowerCase(), la, "");
                if (s < 0) continue;
                var u2 = mod.host.appUsageCount[a.filename] || 0;
                out.push({ kind: "bin", key: a.filename, name: a.name, sub: "command", icon: "", entry: null,
                           exec: a.exec, rank: s - 10 + Math.min(u2 * 2, 30) });
            }
        }
        out.sort(function(x, y) { return (y.rank - x.rank) || x.name.localeCompare(y.name); });
        return out.slice(0, q === "" ? 5 : 40);
    }

    // ---- music mode: "m/" + words searches Navidrome while you type (results come from navidrome.items) ----
    readonly property bool launcherIsNavi: /^m\//i.test(launcherQuery.trim())
    property bool naviSearchUsed: false

    Timer {
        id: naviSearchTimer
        interval: 300
        repeat: false
        onTriggered: mod.naviSearchNow()
    }

    function naviSearchNow() {
        var q = launcherQuery.trim().replace(/^m\//i, "").trim();
        if (!mod.host.navidrome || q === "") return;
        naviSearchUsed = true;
        mod.host.navidrome.search(q);
    }

    // Enter right after typing: run the search now instead of using the old results. True = it did that.
    function naviFlush() {
        if (!naviSearchTimer.running) return false;
        naviSearchTimer.stop();
        naviSearchNow();
        return true;
    }

    function naviQuery() { return launcherQuery.trim().replace(/^m\//i, "").trim(); }

    // Music mode shows NO songs at first: a hint while the field is empty, "Loading" while the search runs, then only the results
    function naviResults() {
        var n = mod.host.navidrome;
        var info = function(key, name, sub) {
            return [{ kind: "navi_empty", key: key, name: name, sub: sub, icon: "audio-x-generic", entry: null, exec: "", rank: 0 }];
        };
        if (!n) return info("navi_none", I18n.tr("Navidrome is not available"), I18n.tr("Turn on Server mode and connect first"));
        var q = naviQuery();
        if (q === "") return info("navi_hint", I18n.tr("Search Navidrome"), I18n.tr("Type the name of a song or an album"));
        if (n.searchFailedQuery === q) return info("navi_failed", I18n.tr("Search failed"), I18n.tr("Check the Navidrome connection"));
        if (n.searchDoneQuery !== q) return info("navi_loading", I18n.tr("Loading…"), I18n.fmt("Searching for \"%1\"", q));
        var it = n.items, out = [];
        for (var i = 0; i < it.length && out.length < 40; i++) {
            var r = it[i], isAlb = r.kind === "album";
            out.push({ kind: isAlb ? "navi_album" : "navi_song", key: "navi_" + i, name: r.title,
                       sub: (isAlb ? I18n.tr("Album") : I18n.tr("Song")) + (r.sub ? "  \u00B7  " + r.sub : "") + "  \u00B7  " + I18n.tr("Enter plays"),
                       icon: isAlb ? "media-optical" : "audio-x-generic", idx: i, entry: null, exec: "", rank: 0 });
        }
        if (out.length === 0) return info("navi_none_found", I18n.tr("No results"), I18n.fmt("Nothing found for \"%1\"", q));
        return out;
    }

    // True while the launcher shows the clipboard history (mode chip says "Clip")
    readonly property bool launcherIsClip: /^(clipboard|clip)(\s|$)/i.test(launcherQuery.trim())

    // Clipboard history rows for the launcher. Newest first, at most clipLauncherCount (Config > Extras).
    // clipHistory / clipLauncherCount are read in here, so the list updates by itself when something new is copied.
    function clipboardResults(filter) {
        var h = mod.host.clipboard.clipHistory;
        var out = [];
        for (var i = 0; i < h.length; i++) {
            var t = h[i];
            if (filter !== "" && t.toLowerCase().indexOf(filter) < 0) continue;
            var flat = t.replace(/\s+/g, " ").trim();
            var lines = t.split("\n").length;
            out.push({ kind: "clip", key: "clip_" + i,
                       name: flat.length > 90 ? flat.substring(0, 90) + "\u2026" : flat,
                       sub: (out.length === 0 && filter === "" ? I18n.tr("Latest") + "  \u00B7  " : "") + t.length + " " + I18n.tr("chars") + (lines > 1 ? "  \u00B7  " + lines + " " + I18n.tr("lines") : "") + "  \u00B7  " + I18n.tr("Enter copies"),
                       icon: "edit-paste", entry: null, exec: "", clipText: t, rank: 0 });
            if (out.length >= mod.host.clipboard.clipLauncherCount) break;
        }
        if (out.length === 0) {
            out.push({ kind: "clip_empty", key: "clip_empty",
                       name: h.length === 0 ? I18n.tr("Clipboard history is empty") : I18n.tr("No matches"),
                       sub: h.length === 0 ? I18n.tr("Text you copy shows up here") : I18n.tr("Nothing in the history contains that"),
                       icon: "edit-paste", entry: null, exec: "", rank: 0 });
        }
        return out;
    }

    function launchResult(r) {
        if (!r) return;

        // Clipboard history
        if (r.kind === "clip_empty") return;
        if (r.kind === "clip") {
            mod.host.launcherVisible = false;
            mod.host.clipboard.clipSelect(r.clipText);
            return;
        }

        // Music search (play first, then close: closing clears the search, see onLauncherVisibleChanged)
        if (r.kind === "navi_empty") return;
        if (r.kind === "navi_song") { mod.host.navidrome.openRow(r.idx); mod.host.launcherVisible = false; return; }
        if (r.kind === "navi_album") { mod.host.navidrome.playAlbumRow(r.idx); mod.host.launcherVisible = false; return; }

        // Control center tab
        if (r.kind === "cc_tab") {
            mod.host.openCcTab(r.tab, r.subTab);
            return;
        }

        // Built-in Config app
        if (r.kind === "config_app") {
            mod.host.openConfigApp("");
            return;
        }

        // "w/live": open the wallpaper picker with only the Steam workshop wallpapers
        if (r.kind === "wp_live") {
            mod.host.wpSourceFilter = "Workshop";
            mod.host.launcherVisible = false;
            if (!mod.host.wallpaper.getWorkshopFoldersProc.running) mod.host.wallpaper.getWorkshopFoldersProc.running = true;
            Qt.callLater(function() { mod.host.wallpaperPickerVisible = true; });
            return;
        }

        // Wallpaper folder selection
        if (r.kind === "wp_dir") {
            if (!r.exec) return;
            
            // r.path = a folder outside ~/wallpapers (e.g. ~/Downloads); otherwise a sub folder of ~/wallpapers
            var targetFolder = r.path ? r.path : Quickshell.env("HOME") + "/wallpapers/" + r.exec;
            mod.host.wallpaperDir = targetFolder;
            mod.host.saveSettings();   // remember the folder across config reloads / restarts
            
            if (mod.host.wallpaper !== undefined) {
                mod.host.wallpaper.getWorkshopFoldersProc.running = true;
            }
            
            mod.host.launcherVisible = false;
            mod.host.pushNotification("Wallpaper", "Folder selected", r.exec + " folder loaded successfully.", false);
            return;
        }

        var c = mod.host.appUsageCount[r.key] || 0;
        mod.host.appUsageCount[r.key] = c + 1;
        mod.host.appUsageCount = mod.host.appUsageCount;
        var lines = [];
        for (var k in mod.host.appUsageCount) lines.push(k + "|" + mod.host.appUsageCount[k]);
        mod.host.saveUsageProc.data = lines.join("\n");
        mod.host.saveUsageProc.running = true;
        mod.host.launcherVisible = false;
        if (r.kind === "app" && r.entry) {
            r.entry.execute();
        } else {
            mod.host.runProc.cmdText = r.exec;
            Qt.callLater(function() { mod.host.runProc.running = true; });
        }
    }
}
