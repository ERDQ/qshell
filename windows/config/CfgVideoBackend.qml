import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgVideoBackend    (was CfgVideoBackend.qml)
//   Auto     = mpvpaper when it is installed, otherwise the built-in player
//   Built-in = Qt Multimedia inside the shell (grows the shell by hundreds of MB that are only freed by restarting it)
//   mpvpaper = separate process: GPU decoding, pauses while covered, all memory returns to the system when it stops
// ---------------------------------------------------------------------
Column {
    id: self
    required property var rootWindow
    width: 340
    spacing: 6

    Text {
        text: I18n.tr("Video player (mp4 wallpapers)")
        color: rootWindow.themeFg
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }
    Flow {
        width: parent.width
        spacing: 6
        Repeater {
            model: [ { id: "auto", n: "Auto" }, { id: "builtin", n: "Built-in" }, { id: "mpvpaper", n: "mpvpaper" } ]
            delegate: Rectangle {
                id: chip
                required property var modelData
                property bool on: rootWindow.wallpaper.videoBackend === modelData.id
                width: chipText.implicitWidth + 22
                height: 28
                radius: rootWindow.radiusM
                color: on ? rootWindow.themeAccent : (chipMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                Text {
                    id: chipText
                    anchors.centerIn: parent
                    text: I18n.tr(chip.modelData.n)
                    color: chip.on ? rootWindow.themeOnAccent : rootWindow.themeFg
                    font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
                    font.pixelSize: rootWindow.fsSmall
                    font.bold: chip.on
                }
                MouseArea {
                    id: chipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { rootWindow.wallpaper.videoBackend = chip.modelData.id; rootWindow.wallpaper.mpvpaperBroken = false; rootWindow.saveSettings(); }
                }
            }
        }
    }
    Text {
        width: parent.width
        wrapMode: Text.WordWrap
        text: !rootWindow.wallpaper.mpvpaperChecked ? ""
            : rootWindow.wallpaper.mpvpaperBroken ? I18n.tr("mpvpaper failed to start: the built-in player is used (pick it again to retry).")
            : rootWindow.wallpaper.mpvpaperOk ? I18n.tr("mpvpaper found: ") + (rootWindow.wallpaper.videoExternal ? I18n.tr("it plays your mp4 wallpapers (separate process, memory is freed when you switch).") : I18n.tr("not used right now (Built-in is selected)."))
            : I18n.tr("mpvpaper not found: the built-in player is used. Install mpvpaper (AUR: mpvpaper) to keep the shell small.")
        color: rootWindow.themeMuted
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall - 1
    }
}
