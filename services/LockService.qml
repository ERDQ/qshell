import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io

// ---------------------------------------------------------------------
// LockService - the screensaver "lock": idle timer, media guard, its FIFO, empty workspace, lock / unlock, clock font, picture.
// The window itself is windows/Overlays.qml > LockScreen. One instance, rootWindow.screenLock.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // =====================================================================
    //  [38] LOCK SCREEN
    //       Replaces hyprlock. After lockMinutes without input (or on "Lock" in the power menu / control center, or
    //       `echo LOCK > $XDG_RUNTIME_DIR/qs-shell/fifo`) the shell jumps to an empty workspace and covers every screen with Overlays.qml > LockScreen.
    //       There is no password: a click, a tap or any key opens it again, and the workspace you came from comes back.
    // =====================================================================
    property bool lockEnabled: true          // lock automatically when idle
    property int lockMinutes: 5              // 1 .. 60
    property bool lockEmptyWs: true          // jump to an empty workspace while locked (windows are not visible behind it)
    property int lockAnimPct: 100            // speed of the lock screen animation in %, 40 .. 300 (Config > Animations; higher = faster)
    property string lockFont: "SF Pro Rounded"       // clock font on the lock screen: the name of an installed font (Config > Extras)
    property int lockFontWeight: 800                 // 400 regular .. 900 black. Pick a weight the font really has (else Qt fakes it: lumpy edges)
    property int lockBlur: 40                // wallpaper blur on the lock screen in %, 0 = sharp (Config > Extras)
    property int lockGlow: 60                // accent glow around the big clock in %, 0 = off (Config > Extras)
    property bool lockHideWindows: true      // the lock screen covers the windows with the (blurred) wallpaper; off: they stay visible behind it (Config > Extras)
    property bool lockMediaGuard: true       // idle lock waits while something other than Navidrome plays sound
    property double lockStartMs: 0           // when lockNow() last ran
    property bool lockActive: false          // the lock screen is up
    property var lockPrevWs: null            // workspace to come back to: { id, name }

    // ---- lock screen + the REAL pill ----
    // Layers: lock background = Top (it covers the windows), the island is raised to Overlay while the lock UI is up (so the real pill is
    // drawn above the background), the lock's clock + input window = Overlay, mapped after the island was raised (so it is above the pill).
    // Exception: with a fullscreen window the background must be on Overlay to cover it (the pill is below it then).
    property bool lockBgOverlay: false
    property bool lockUiUp: false                              // from the moment of locking until the closing animation is over
    readonly property bool lockPillUp: lockUiUp && !lockBgOverlay

    // The pill is only there for the clock: it opens when the lock starts, the clock leaves it, the pill closes again and stays closed while
    // the screen is locked. On unlocking it opens, the clock goes back in, then it returns to its normal state (Overlays.qml > LockScreen sets lockPillForce).
    property bool lockPillForce: false
    readonly property bool lockPillHidden: lockActive && !lockPillForce
    // how long the pill needs to slide in (100 ms delay + slide time, see IslandWindow.qml)
    readonly property int lockPillOpenMs: (mod.host.slideMs > 0 ? 100 : 0) + mod.host.slideMs

    // safety net: if the lock screen windows did not clean up, nothing stays forced
    Timer { id: lockUiTimer; repeat: false; onTriggered: { mod.lockUiUp = false; mod.lockPillForce = false; mod.lockPillClockOff = false; } }

    // ---- notifications and the lock screen ----
    // While the lock screen is up, opening or closing, NO toast is shown (the pill belongs to the lock screen's clock). Notifications that
    // arrive meanwhile wait in notifications.pending (they are already in the control center's list) and are shown 20 ms after the closing
    // animation is over. The pill stays out until then (lockToastWait, see IslandWindow.qml), so it does not close and open again.
    // The volume / brightness indicator is NOT queued: it is simply not shown in that time (CoreState.qml > Core04LiveStatus: showOsdFor).
    readonly property bool lockHoldsToasts: lockActive || lockUiUp || lockToastGraceTimer.running
    readonly property bool lockToastWait: mod.host.notifications.pending.length > 0 && !lockActive

    Timer { id: lockToastGraceTimer; interval: 20; repeat: false; onTriggered: mod.host.notifications.flushHeld() }

    onLockUiUpChanged: {
        if (!lockUiUp && !lockActive) lockToastGraceTimer.restart();   // the closing animation is over: +20 ms
        else lockToastGraceTimer.stop();
    }

    // Commands (both FIFOs) are ignored while the lock screen is up, and while it is about to come up (control center closing).
    readonly property bool lockBlocksInput: lockActive || lockAfterCcTimer.running

    readonly property int lockCloseMs: 1040
    // a lock animation duration at the chosen speed (and at the global "small effects speed", animations off = instant)
    function lockMs(ms) { return mod.host.ui(Math.round(ms * 100 / Math.max(10, lockAnimPct))); }
    // The pill's own clock is hidden while the lock screen's clock is out of the pill (Overlays.qml > LockScreen sets and clears this:
    // the clock window is above the pill and shows the clock instead).
    property bool lockPillClockOff: false
    readonly property bool lockClockHidden: lockPillClockOff

    // ext-idle-notify (Hyprland supports it). respectInhibitors: a video player / browser that inhibits idle prevents the lock,
    // exactly like it would with hypridle. Not every app does that, so there are two more guards: the monitor is switched off while
    // a window is fullscreen and while the screen is locked (the idle time starts again afterwards), and before locking,
    // audioPlaying() asks whether anything makes sound: then the lock waits and asks again every 30 s (Config > Extras can turn
    // this off). The Navidrome music client does not count (music should not keep the screen unlocked).
    IdleMonitor {
        id: lockIdleMon
        enabled: mod.host.settingsLoaded && mod.lockEnabled && !mod.host.fullscreenActive && !mod.lockActive
        timeout: mod.lockMinutes * 60
        respectInhibitors: true
        onIsIdleChanged: { if (isIdle) mod.lockIdleCheck(); }
    }

    function lockIdleCheck() {
        if (!lockIdleMon.isIdle || mod.host.fullscreenActive || lockActive) return;
        if (!lockMediaGuard) { lockStart(); return; }
        if (!lockMediaProc.running) lockMediaProc.running = true;
    }

    // Is anything other than the Navidrome client making sound? Two sources, either one is enough:
    //   - the audio streams (pactl): every app that plays sound, with or without media controls. A paused stream is "corked",
    //     a muted one is not heard: neither counts.
    //   - media players (playerctl, if installed): also catches a video that plays muted.
    function audioPlaying(text) {
        var parts = String(text).split("@@PLAYERS@@");
        var streams = parts[0].split(/^Sink Input #/m);
        for (var i = 1; i < streams.length; i++) {
            var s = streams[i];
            if (!/^\s*Corked: no\s*$/m.test(s) || /^\s*Mute: yes\s*$/m.test(s)) continue;
            if (/^\s*(application\.name|node\.name) = ".*navidrome.*"\s*$/mi.test(s)) continue;
            return true;
        }
        var lines = (parts[1] || "").split("\n");
        for (var j = 0; j < lines.length; j++) {
            var l = lines[j].trim();
            var sep = l.lastIndexOf("|");
            if (sep >= 0 && l.substring(sep + 1) === "Playing" && !/navidrome/i.test(l.substring(0, sep))) return true;
        }
        return false;
    }

    Process {
        id: lockMediaProc
        command: ["bash", "-c", "LC_ALL=C pactl list sink-inputs 2>/dev/null; echo @@PLAYERS@@; playerctl -a metadata --format '{{playerName}}|{{status}}' 2>/dev/null; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (mod.audioPlaying(this.text)) lockMediaRetry.restart();      // something is playing: ask again in 30 s
                else if (lockIdleMon.isIdle) mod.lockStart();
            }
        }
    }
    Timer { id: lockMediaRetry; interval: 30000; repeat: false; onTriggered: mod.lockIdleCheck() }

    // Own FIFO for the lock screen. It is the ONLY one that is read while the lock screen is up:
    //     echo LOCK   > $XDG_RUNTIME_DIR/qs-shell/lock_fifo      lock (and unlock again when it is already locked: one key does both)
    //     echo UNLOCK > $XDG_RUNTIME_DIR/qs-shell/lock_fifo      unlock
    //     echo TOGGLE > $XDG_RUNTIME_DIR/qs-shell/lock_fifo      lock / unlock
    //     echo MEDIA_PAUSE > $XDG_RUNTIME_DIR/qs-shell/lock_fifo  (also MEDIA_PLAY, MEDIA_TOGGLE, MEDIA_STOP, MEDIA_NEXT, MEDIA_PREV: music keys while locked)
    Process {
        id: lockFifoProc
        running: true
        command: ["bash", Quickshell.shellPath("scripts/qs-fifo.sh"), "lock_fifo", "/tmp/qs_lock_fifo"]
        stdout: SplitParser {
            onRead: (line) => {
                var cmd = line.trim().toUpperCase();
                // the same command that locks also unlocks: LOCK while the screen is locked opens it again (bind one key to it)
                if (cmd === "LOCK" || cmd === "SCREENSAVER") { if (mod.lockActive) mod.lockStop(); else mod.lockStart(); }
                else if (cmd === "UNLOCK") mod.lockStop();
                else if (cmd === "TOGGLE" || cmd === "TOGGLE_LOCK") { if (mod.lockActive) mod.lockStop(); else mod.lockStart(); }
                else mod.host.mediaFifo(cmd);          // MEDIA_PAUSE, MEDIA_PLAY, ... also work while locked (see Core.qml > Core14SmallHelpers)
            }
        }
    }

    // How long the control center needs to close (ms, before the animation speed setting). If the lock was asked for while the
    // control center is open, the lock waits this long so the two animations do not play on top of each other.
    property int lockWaitCcMs: 320
    Timer { id: lockAfterCcTimer; repeat: false; onTriggered: mod.lockNow() }

    // installed families: the shell's scanned list (Config > Fonts) plus Qt's own list
    function lockFontList() {
        var qf = Qt.fontFamilies();
        if (!mod.host.fonts.fontFamilies || mod.host.fonts.fontFamilies.length === 0) return qf;
        var seen = {}, out = [];
        var all = mod.host.fonts.fontFamilies.concat(qf);
        for (var i = 0; i < all.length; i++) { var k = all[i].toLowerCase(); if (!seen[k]) { seen[k] = true; out.push(all[i]); } }
        return out;
    }
    // the installed font family that matches a typed name (case does not matter), "" when there is none
    function lockFontResolve(name) {
        var want = String(name || "").trim().toLowerCase();
        if (want === "") return "";
        var have = lockFontList();
        for (var i = 0; i < have.length; i++) if (have[i].toLowerCase() === want) return have[i];
        return "";
    }
    // up to 6 installed families that contain the typed text (suggestions for a name that is not installed)
    function lockFontMatches(name) {
        var want = String(name || "").trim().toLowerCase();
        if (want === "") return [];
        var have = lockFontList(), out = [];
        for (var i = 0; i < have.length && out.length < 6; i++) if (have[i].toLowerCase().indexOf(want) >= 0) out.push(have[i]);
        return out;
    }
    // the font the lock clock really uses: the typed one; if it is not installed a clean sans (NOT the UI font: that is a monospace
    // font with slab serifs on the "1")
    function lockFontEffective() {
        var f = lockFontResolve(lockFont);
        if (f !== "") return f;
        // rounded fonts first (the iOS lock screen look), then plain sans fonts
        var alt = ["SF Pro Rounded", "SF Compact Rounded", "Nunito", "Varela Round", "M PLUS Rounded 1c", "SF Compact Display", "SF Pro Display", "Inter Display", "Inter", "Roboto", "Noto Sans", "Cantarell", "Open Sans", "DejaVu Sans"];
        for (var i = 0; i < alt.length; i++) { var r = lockFontResolve(alt[i]); if (r !== "") return r; }
        return mod.host.uiFont;
    }

    // switch workspace with the syntax the running Hyprland expects (Lua config or classic)
    function focusWorkspace(target) {
        if (Hyprland.usingLua)
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + JSON.stringify(target) + " })");
        else
            Hyprland.dispatch("workspace " + target);
    }

    function lockStart() {
        // not while a window is fullscreen (a game, a video): the lock FIFOs, the keybinds and the idle timer all end up here.
        // Unlocking still works (lockStop), so a lock that is already up can always be closed.
        if (lockActive || lockAfterCcTimer.running || mod.host.fullscreenActive) return;
        if (mod.host.ccVisible) {
            // close the control center first, lock when it is gone
            mod.host.ccVisible = false;
            lockAfterCcTimer.interval = Math.max(1, mod.host.ui(lockWaitCcMs));
            lockAfterCcTimer.restart();
            return;
        }
        lockNow();
    }

    function lockNow() {
        if (lockActive) return;
        // every panel goes away, the lock screen is the only thing left
        mod.host.launcherVisible = false; mod.host.ccVisible = false; mod.host.powerVisible = false; mod.host.clipboard.clipVisible = false;
        mod.host.wallpaperPickerVisible = false; mod.host.islandExpandedByShortcut = false;
        // a toast / volume indicator that is on screen right now goes away (the toasts are in the notification list anyway)
        mod.host.notifications.toasts = []; mod.host.osdVisible = false; mod.host.osdTimer.stop();
        if (lockEmptyWs) {
            var w = Hyprland.focusedWorkspace;
            // no window on this workspace: there is nothing to hide, so no workspace switch now and nothing to give back when unlocking
            var nWin = (w && w.toplevels && w.toplevels.values) ? w.toplevels.values.length : -1;      // -1 = not known: act as before
            if (nWin === 0) {
                lockPrevWs = null;
            } else {
                lockPrevWs = w ? { id: w.id, name: w.name } : null;
                focusWorkspace("empty");
            }
        } else {
            lockPrevWs = null;
        }
        lockBgOverlay = mod.host.fullscreenActive;
        lockUiTimer.stop();
        lockStartMs = Date.now();                // Overlays.qml > LockScreen: windows created within 2 s of this play the opening animation
        lockUiUp = true;
        lockPillForce = true;                    // the pill opens (if it was hidden); Overlays.qml > LockScreen lets it go when the clock has left it
        lockActive = true;
    }

    function lockStop() {
        if (!lockActive) return;
        lockUiTimer.interval = Math.max(1000, lockMs(4000));
        lockUiTimer.restart();
        lockActive = false;                      // Overlays.qml > LockScreen plays its closing animation by itself
        var w = lockPrevWs;
        lockPrevWs = null;
        if (w) focusWorkspace(w.id > 0 ? w.id : "name:" + w.name);
        // Give the focus back to a window only when there may be one: not after a lock on an empty desktop (nothing was switched,
        // nothing to focus; that restore step has nothing to do there and nothing should be sent to the compositor).
        if (w || !lockEmptyWs) lockRefocusTimer.restart();
    }

    // after the workspace switch: give the keyboard focus back to the window that had it
    Timer { id: lockRefocusTimer; interval: 250; repeat: false; onTriggered: mod.host.refocusProc.running = true }

    // Picture the lock screen shows = the wallpaper that is on the desktop right now.
    // Images: the image itself. Videos / Wallpaper Engine items: their preview from the picker list (the wallpaper app draws
    // those itself, so there is no image file to show).
    readonly property string lockWallpaper: {
        var cur = mod.host.wallpaperImage !== "" ? mod.host.wallpaperImage : mod.host.currentWallpaper;
        if (cur === "") return "";
        if (!mod.host.wallpaper.isVideoPath(cur) && /\.(jpe?g|png|webp|bmp)$/i.test(cur)) return cur;
        var l = mod.host.wallpaperFolders;
        for (var i = 0; i < l.length; i++) {
            if (l[i].folderPath === cur && l[i].previewPath !== "" && l[i].previewPath !== "-") return l[i].previewPath;
        }
        return mod.host.wallpaper.wallpaperStill;
    }
}
