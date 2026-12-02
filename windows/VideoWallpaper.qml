import QtQuick
import QtMultimedia

// MP4 wallpaper layer. Loaded lazily by shell.qml (Loader), so the shell still works
// if Qt Multimedia is not installed (a notification explains what is missing).
// Put this file in the same folder as shell.qml.
//
// Arch: sudo pacman -S qt6-multimedia qt6-multimedia-ffmpeg
Item {
    id: root
    property url source
    // true while the wallpaper is covered (fullscreen window, lock screen): the video is paused, so nothing is decoded
    property bool hold: false
    // a video that is loaded (stopped / paused / looping around) and may be shown, but is not playing
    readonly property bool needsPlay: !hold && player.playbackState !== MediaPlayer.PlayingState
            && (player.mediaStatus === MediaPlayer.LoadedMedia || player.mediaStatus === MediaPlayer.BufferedMedia
                || player.mediaStatus === MediaPlayer.EndOfMedia || player.mediaStatus === MediaPlayer.StalledMedia)
    onHoldChanged: {
        if (hold) { if (player.playbackState === MediaPlayer.PlayingState) player.pause(); }
        else if (needsPlay) player.play();
    }
    // safety net: if the video is still not playing a moment after it was released, start it again (stops by itself once it plays)
    Timer { interval: 300; repeat: true; running: root.needsPlay; onTriggered: player.play() }

    VideoOutput {
        id: out
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }

    // No AudioOutput on purpose: wallpapers are silent.
    MediaPlayer {
        id: player
        source: root.source
        videoOutput: out
        loops: MediaPlayer.Infinite
        onMediaStatusChanged: {
            if (root.needsPlay) play();
        }
    }

    Component.onDestruction: player.stop()
}
