import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// WallpaperService - the wallpaper backend: folder / workshop scan, previews, awww (images), mpvpaper or the built-in player (mp4),
// matugen colours. One instance, rootWindow.wallpaper. Which picture is on the desktop (wallpaperImage, currentWallpaper, the folder)
// is still state of the shell and reached through `host`.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // =====================================================================
    //  [24] WALLPAPER PICKER BACKEND
    //       Folder scan script, preview generation for gif / video, applying images, videos and Steam workshop wallpapers.
    // =====================================================================
    // The wallpaper picker lists: the current folder only (chosen with "w/" in the launcher; ~/Downloads is one of the choices)
    // (jpg, jpeg, png, webp, bmp, mp4) plus the sub folders of the Steam workshop (appid 431960, one item per folder).
    // Workshop items are NOT drawn by Quickshell: only "apply this folder" is sent to the wallpaper app.
    // Their previews may be gifs: gifs are only shown (animated) in the picker, they are never set as wallpaper.
    // Newest first. Previews: images / mp4 are converted once into small jpgs (~/.cache/qs-wp-thumbs, mp4 needs ffmpeg).
    property alias getWorkshopFoldersProc: getWorkshopFoldersProc
    property alias applyWallpaperProc: applyWallpaperProc

    property string wpListJson: ""

    Process {
        id: wpEnhanceProc
        command: ["bash", Data.script("wallpaper-previews.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                var n = parseInt(this.text.trim());
                if (!isNaN(n) && n > 0 && !getWorkshopFoldersProc.running) getWorkshopFoldersProc.running = true;
            }
        }
    }

    Process {
        id: getWorkshopFoldersProc
        running: true
        command: ["bash", Data.script("wallpaper-scan.sh")]
        environment: ({"WP_DIR": mod.host.wallpaperDir})
        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text === mod.wpListJson) return;
                mod.wpListJson = this.text;
                var lines = this.text.split("\n");
                var newList = [];
                for (var i = 0; i + 3 < lines.length; i += 4) {
                    var filePath = lines[i].trim();
                    if (filePath === "") continue;
                    var pv = lines[i + 1].trim();
                    newList.push({
                        folderPath: filePath,
                        previewPath: pv,
                        folderName: filePath.substring(filePath.lastIndexOf("/") + 1),
                        title: lines[i + 2].trim(),
                        source: lines[i + 3].trim(),
                        isVideo: mod.isVideoPath(filePath),
                        isGif: mod.isGifPath(pv)
                    });
                }
                mod.host.wallpaperFolders = newList;
                if (!wpEnhanceProc.running) wpEnhanceProc.running = true;
            }
        }
    }

    function isVideoPath(p) { return /\.mp4$/i.test(String(p)); }

    // ---- video wallpaper backend ----
    // "builtin" = Qt Multimedia inside the shell (Overlays.qml > WallpaperWindow). It works everywhere, but Qt Multimedia + ffmpeg grow the shell by several
    //             hundred MB, and that memory is NOT given back when you switch to an image again (only a shell restart frees it).
    // "mpvpaper" = a separate process (mpvpaper, github.com/GhostNaN/mpvpaper): decodes with the GPU (hwdec), pauses by itself while the wallpaper
    //             is covered, and when it is stopped ALL of its memory goes back to the system. The shell stays small.
    // "auto"    = mpvpaper when it is installed, else builtin.
    property string videoBackend: "auto"
    function videoBackendValid(v) { return /^(auto|builtin|mpvpaper)$/.test(String(v)); }
    property bool mpvpaperOk: false              // `mpvpaper` found in PATH
    property bool mpvpaperChecked: false         // the check has run (the built-in player waits for it, so it is not loaded for nothing)
    property bool mpvpaperBroken: false          // it quit right after start: the built-in player takes over
    readonly property bool videoExternal: mpvpaperOk && !mpvpaperBroken && videoBackend !== "builtin"
    readonly property bool videoBuiltin: mpvpaperChecked && !videoExternal && isVideoPath(mod.host.wallpaperImage)

    Process {
        running: true
        command: ["bash", "-c", "command -v mpvpaper >/dev/null 2>&1 && echo YES || echo NO"]
        stdout: StdioCollector {
            onStreamFinished: { mod.mpvpaperOk = this.text.trim() === "YES"; mod.mpvpaperChecked = true; }
        }
    }

    // the video file mpvpaper should be playing right now ("" = nothing)
    readonly property string wantVideoFile: (videoExternal && isVideoPath(mod.host.wallpaperImage)) ? String(mod.host.wallpaperImage) : ""
    property bool videoStopReq: false
    property double videoStartMs: 0

    Process {
        id: mpvpaperProc
        property string file: ""
        // an older mpvpaper left over from a previous shell run is stopped first; -p = pause while the wallpaper is covered
        command: file === "" ? [] : ["bash", "-c", "pkill -x mpvpaper 2>/dev/null; exec mpvpaper \"$@\"", "mpvpaper",
                                     "-p", "-o", "no-audio loop hwdec=auto-safe panscan=1.0 demuxer-max-bytes=16MiB demuxer-max-back-bytes=4MiB",
                                     "ALL", file]
        onExited: (code, status) => mod.mpvpaperExited(code)
    }

    onWantVideoFileChanged: {
        videoStopReq = true;
        mpvpaperProc.running = false;
        videoStartTimer.restart();               // the old one needs a moment to quit before the new one starts
    }

    Timer {
        id: videoStartTimer
        interval: 150
        repeat: false
        onTriggered: {
            mod.videoStopReq = false;
            var f = mod.wantVideoFile;
            mpvpaperProc.file = f;
            if (f !== "") { mod.videoStartMs = Date.now(); mpvpaperProc.running = true; }
        }
    }

    function mpvpaperExited(code) {
        if (videoStopReq || wantVideoFile === "") return;                 // we stopped it ourselves
        if (code !== 0 && Date.now() - videoStartMs < 3000) {             // died right away: something is wrong with mpvpaper / the file
            mpvpaperBroken = true;
            mod.host.pushNotification("Wallpaper", "mpvpaper could not play the video", "The built-in player is used instead (Config > Wallpaper > Video player).", true);
        }
    }

    function isGifPath(p) { return /\.gif$/i.test(String(p)); }

    property string wallpaperStill: ""      // still frame shown under / instead of a video wallpaper

    property bool videoWarned: false

    function videoWallpaperFailed() {
        if (videoWarned) return;
        videoWarned = true;
        mod.host.pushNotification("Wallpaper", "Video wallpaper unavailable", "mp4 wallpapers need Qt Multimedia (Arch: qt6-multimedia and a backend such as qt6-multimedia-ffmpeg)", true);
    }

    // Image wallpapers are drawn by awww (daemon, ~2.5 MB; started on demand by scripts/wallpaper-awww.sh). Quickshell only draws mp4
    // wallpapers itself (Overlays.qml > WallpaperWindow, Qt Multimedia). This process saves the selection and runs matugen on the image:
    // the Material You palette goes to ~/.cache/qs_matugen.json and its primary color to ~/.cache/qs_theme_accent
    // (see scripts/wallpaper-colors.sh). For debugging, output is written to $XDG_RUNTIME_DIR/qs-shell/wallpaper.log.
    Process {
        id: applyWallpaperProc
        // The accent file is rewritten by this process: reload once when it finishes (replaces the old 5 s polling timer)
        onRunningChanged: if (!running) mod.host.accentReloadTimer.restart()
        property string targetFolder: ""
        command: targetFolder === "" ? [] : ["bash", Data.script("wallpaper-colors.sh")]
        environment: ({"TARGET_FILE": targetFolder, "MG_MODE": "dark", "MG_SCHEME": mod.host.matugen.matugenScheme, "MG_TEMPLATES": mod.host.matugen.matugenTemplates ? "1" : "0"})
    }

    // ---- awww: sets an image wallpaper ----
    Process {
        id: awwwProc
        property string img: ""
        property string type: "grow"
        property real dur: 0.9
        command: img === "" ? [] : ["bash", Data.script("wallpaper-awww.sh")]
        environment: ({"AWWW_IMG": img, "AWWW_TYPE": type, "AWWW_DUR": String(dur)})
        stdout: StdioCollector {
            onStreamFinished: {
                var t = this.text.trim();
                if (t.indexOf("MISSING") >= 0)
                    mod.host.pushNotification("Wallpaper", "awww not found", "Image wallpapers are drawn by awww (the renamed swww). Install it and apply the wallpaper again.", true);
                else if (t.indexOf("FAILED") >= 0)
                    mod.host.pushNotification("Wallpaper", "awww could not set the wallpaper", t.substring(0, 160), true);
            }
        }
    }

    // awww transition type (Config > Wallpaper). By default the duration follows the shell's animation speed (ui(): "small effects speed",
    // 0 = animations off = no transition). Config > Wallpaper can turn that off: then wpSpeedPct (25 .. 400 %, higher = faster) is used.
    property string wpTransition: "grow"
    property bool wpFollowAnim: true          // true: follow the shell's animation speed (default)
    property int wpSpeedPct: 100              // own speed in %, only used when wpFollowAnim is false
    readonly property var wpTransitionTypes: ["grow", "outer", "center", "wipe", "wave", "fade", "simple", "left", "right", "top", "bottom", "any", "random"]

    // instant = true: no transition (shell start)
    function awwwSet(path, instant) {
        if (!path || isVideoPath(path) || isGifPath(path)) return;
        awwwStopTimer.stop();             // an image is coming: a pending stop must not kill the daemon after it started
        awwwStopProc.running = false;
        awwwProc.running = false;
        awwwProc.img = path;
        var ms = wpFollowAnim ? mod.host.ui(900) : Math.round(900 * 100 / Math.max(10, wpSpeedPct));
        awwwProc.type = (instant || ms <= 0) ? "none" : wpTransition;
        awwwProc.dur = Math.max(0.05, ms / 1000);
        awwwProc.running = true;
    }

    // an mp4 wallpaper (mpvpaper / built-in player) does not need awww: it is stopped once the new wallpaper is up
    // (after a short delay, so there is no black flash) and starts again by itself (scripts/wallpaper-awww.sh) when an image is applied.
    Process { id: awwwStopProc; command: ["bash", "-c", Data.awwwStopScript] }
    Timer {
        id: awwwStopTimer
        repeat: false
        onTriggered: { awwwProc.running = false; awwwStopProc.running = false; awwwStopProc.running = true; }
    }
    function awwwStopLater(ms) { awwwStopTimer.interval = ms; awwwStopTimer.restart(); }

    property bool appHandedOff: false

    Process {
        id: sendWpProc
        property string target: ""
        command: target === "" ? [] : ["bash", Data.script("wallpaper-send.sh")]
        environment: ({"WP_TARGET": target})
        stdout: StdioCollector {
            onStreamFinished: {
                if (sendWpProc.target === "@clear") return;
                if (this.text.trim() === "RUNNING") {
                    mod.appHandedOff = true;
                    wpHandoffTimer.restart();
                } else {
                    mod.host.pushNotification("Wallpaper", "Wallpaper app is not running", "The request is saved and is applied as soon as the app starts.", true);
                }
            }
        }
    }

    // The last image (awww) stays under the app; Quickshell's video layer / lock screen fallback steps aside after a moment
    Timer {
        id: wpHandoffTimer
        interval: 2500
        repeat: false
        onTriggered: {
            if (!mod.appHandedOff) return;
            mod.host.wallpaperPrev = "";
            mod.wallpaperStill = "";
            mod.host.wallpaperImage = "";
        }
    }

    function sendToWallpaperApp(target) {
        sendWpProc.running = false;
        sendWpProc.target = target;
        sendWpProc.running = true;
    }

    function applyWorkshopWallpaper(dir) {
        if (!dir) return;
        mod.host.currentWallpaper = dir;
        sendToWallpaperApp(dir);
    }

    // Immediately sets the selected image as wallpaper (springs in over the previous image)
    function applyWallpaperFile(path, still) {
        if (!path) return;
        appHandedOff = false;
        wpHandoffTimer.stop();
        sendToWallpaperApp("@clear");     // the app must not keep drawing an old workshop wallpaper over this one
        wallpaperStill = isVideoPath(path) ? (still || "") : "";
        mod.host.wallpaperImage = path;
        awwwSet(path, false);                         // images: awww draws them (a video is drawn by Overlays.qml > WallpaperWindow over the last image)
        applyWallpaperProc.targetFolder = path;
        applyWallpaperProc.running = false;
        applyWallpaperProc.running = true;
        if (isVideoPath(path)) awwwStopLater(2500);   // a video replaces awww's picture (the video layer is up by then)
    }
}
