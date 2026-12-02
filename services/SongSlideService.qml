import QtQuick
import Quickshell
import Quickshell.Io
import qs.data

// ---------------------------------------------------------------------
// SongSlideService - when the song changes: which way the title slides and how long it takes.
// One instance, rootWindow.songSlide.
// ---------------------------------------------------------------------
Scope {
    id: mod
    required property var host

    // ---- song change animation (expanded layout + the desktop music widget) ----
    property int trackAnimMs: 420        // duration in ms, 150 .. 1200
    property bool trackAnimFade: true    // fade in / out while sliding
    property int trackDir: 1             // direction of the LAST change: +1 = next (moves right), -1 = previous (moves left)
    property int trackChangeSeq: 0       // +1 on every song change: views start their animation when this changes
    property int trackDirHint: 0         // set by "next" / "previous" actions right before they run (0 = unknown)
    property var trackHistory: []

    readonly property string trackKeyNow: (mod.host.navidrome && mod.host.navidrome.active) ? (mod.host.navidrome.current.title + "|" + mod.host.navidrome.current.artist) : ""
    onTrackKeyNowChanged: {
        if (trackKeyNow === "") return;
        trackDir = trackDirectionFor(trackKeyNow);
        trackChangeSeq++;
    }

    // Direction of a song change: an explicit hint (fifo / click) wins; otherwise going back to the song that was playing
    // before the current one counts as "previous", everything else (also the end of a song) as "next".
    function trackDirectionFor(key) {
        var d = trackDirHint;
        trackDirHint = 0;
        var h = trackHistory;
        var back = h.length >= 2 && h[h.length - 2] === key;
        if (d === 0) d = back ? -1 : 1;
        if (d < 0 && back) h.pop(); else h.push(key);
        if (h.length > 30) h.shift();
        trackHistory = h;
        return d;
    }

    // Config > Island: play the animation once without changing the song
    function previewTrackAnim(dir) { trackDir = dir; trackChangeSeq++; }
}
