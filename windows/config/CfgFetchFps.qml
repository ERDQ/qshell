import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.data

// ---------------------------------------------------------------------
// CfgFetchFps    (was CfgFetchFps.qml)
// fetch draws 20 frames a second (so only 5, 10 and 20 are real steps: a cap between two steps would round down to the lower one); every frame is parsed and laid out as text, which is what costs CPU. Fewer frames = less CPU, choppier spin.
// `value` = max frames per second (0 = every frame); picked(n) is sent when it changes.
// ---------------------------------------------------------------------
Column {
    id: self
    required property var rootWindow
    property string label: ""
    property int value: 0
    signal picked(int v)

    width: 340
    spacing: 6

    Text {
        text: I18n.tr(self.label)
        color: rootWindow.themeFg
        font.family: rootWindow.uiFont; font.letterSpacing: rootWindow.fontSpacing
        font.pixelSize: rootWindow.fsSmall
    }
    Flow {
        width: parent.width
        spacing: 6
        Repeater {
            model: [ { id: 5, n: "5 fps" }, { id: 10, n: "10 fps" }, { id: 0, n: "Full (20 fps)" } ]
            delegate: Rectangle {
                id: chip
                required property var modelData
                property bool on: self.value === modelData.id
                width: chipText.implicitWidth + 22
                height: 28
                radius: rootWindow.radiusM
                color: on ? rootWindow.themeAccent : (chipMouse.containsMouse ? rootWindow.themeSurfaceHi : rootWindow.themeAltBg)
                                Text {
                    id: chipText
                    anchors.centerIn: parent
                    text: chip.modelData.n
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
                    onClicked: self.picked(chip.modelData.id)
                }
            }
        }
    }
}
